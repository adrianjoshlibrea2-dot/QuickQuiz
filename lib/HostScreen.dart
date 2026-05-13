import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui'; 
import 'HostDashboard.dart';

class HostLiveScreen extends StatefulWidget {
  final String lobbyCode;
  
  const HostLiveScreen({super.key, required this.lobbyCode});

  @override
  State<HostLiveScreen> createState() => _HostLiveScreenState();
}

class _HostLiveScreenState extends State<HostLiveScreen> {
  List<dynamic> _questions = [];
  bool _isLoading = true;
  String? _deckId;
  String? _deckTitle;
  
  int _currentIndex = 0;
  bool _showAnswer = false; 

  Timer? _timer;
  int _questionDuration = 15; 
  int _timeLeft = 15;
  bool _isPaused = false; 
  
  late String _currentUserName;

  int _currentTab = 0; // 0 = Quiz, 1 = Radar, 2 = Roster

  // --- PREMIUM LUXURY PALETTE ---
  final Color mahoganyRed = const Color.fromARGB(255, 8, 44, 27); // Dark green/black background
  final Color luxuryGold = const Color(0xFFD4AF37); // Rich Gold
  final Color lightGold = const Color(0xFFFFE58F);  // Metallic Shine
  final Color offWhiteBg = const Color(0xFFF8F6F0); // For readable dialogs & chat

  @override
  void initState() {
    super.initState();
    
    final user = FirebaseAuth.instance.currentUser;
    if (user?.displayName != null && user!.displayName!.isNotEmpty) {
      _currentUserName = user.displayName!.toUpperCase();
    } else {
      _currentUserName = user?.email?.split('@').first.toUpperCase() ?? 'HOST';
    }

    _loadQuestions(); 
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadQuestions() async {
    try {
      var lobbyDoc = await FirebaseFirestore.instance.collection('lobbies').doc(widget.lobbyCode).get();
      _deckId = lobbyDoc.data()?['deckId'];
      _deckTitle = lobbyDoc.data()?['deckTitle'];
      _questionDuration = lobbyDoc.data()?['questionDuration'] ?? 15;
      
      var deckDoc = await FirebaseFirestore.instance.collection('decks').doc(_deckId).get();
      
      setState(() {
        _questions = deckDoc.data()?['questions'] ?? [];
        _isLoading = false;
      });
      _startTimer(); 
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _startTimer() {
    _timeLeft = _questionDuration; 
    _showAnswer = false;
    _timer?.cancel();
    
    FirebaseFirestore.instance.collection('lobbies').doc(widget.lobbyCode).update({
      'revealAnswers': false,
    });
    
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_isPaused) return; 

      if (_timeLeft > 0) {
        setState(() => _timeLeft--);
      } else {
        _timer?.cancel();
        setState(() => _showAnswer = true);
        
        FirebaseFirestore.instance.collection('lobbies').doc(widget.lobbyCode).update({
          'revealAnswers': true,
        });
        
        Future.delayed(const Duration(seconds: 4), () {
          if (!mounted) return;
          if (_currentIndex < _questions.length - 1) {
            setState(() {
              _currentIndex++;
            });
            _startTimer(); 
          } else {
            _showFinishedScreen(); 
          }
        });
      }
    });
  }

  Future<void> _endQuizEarly() async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: offWhiteBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('End Quiz Early?', style: TextStyle(fontWeight: FontWeight.bold, color: mahoganyRed)),
        content: const Text('This will force the quiz to end for all students immediately.', style: TextStyle(color: Colors.black87)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(color: Colors.black54))),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red[900], foregroundColor: Colors.white),
            child: const Text('END QUIZ', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      await FirebaseFirestore.instance.collection('lobbies').doc(widget.lobbyCode).update({
        'status': 'finished'
      });
      _timer?.cancel();
      if (mounted) _showFinishedScreen();
    }
  }

  void _showFinishedScreen() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: offWhiteBg, 
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: luxuryGold, width: 2)),
        title: const Text('Quiz Finished! 🎉', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87)), 
        content: const Text('All students have completed the quiz. Let\'s see how they did!', textAlign: TextAlign.center, style: TextStyle(color: Colors.black87)), 
        actions: [
          Center(
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context); 
                Navigator.pushReplacement(
                  context, 
                  MaterialPageRoute(builder: (context) => HostDashboardScreen(deckId: _deckId!, deckTitle: _deckTitle ?? 'Quiz Results'))
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: luxuryGold, 
                foregroundColor: mahoganyRed, 
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))
              ),
              child: const Text('View Leaderboard', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          )
        ],
      ),
    );
  }

  void _openLiveChat() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          height: MediaQuery.of(context).size.height * 0.6, 
          decoration: BoxDecoration(
            color: offWhiteBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, -5))],
          ),
          child: _LiveChatSheet(
            lobbyCode: widget.lobbyCode,
            userName: _currentUserName,
            isHost: true, 
            mahoganyRed: mahoganyRed,
            sheetBg: offWhiteBg,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return Scaffold(backgroundColor: mahoganyRed, body: Center(child: CircularProgressIndicator(color: luxuryGold)));
    if (_questions.isEmpty) return Scaffold(backgroundColor: mahoganyRed, body: Center(child: Text('No questions found.', style: TextStyle(color: luxuryGold))));

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('lobbies').doc(widget.lobbyCode).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data!.exists) {
          _isPaused = (snapshot.data!.data() as Map<String, dynamic>)['isPaused'] ?? false;
        }

        return Scaffold(
          backgroundColor: mahoganyRed, 
          appBar: AppBar(
            title: Text('HOST: ${_deckTitle ?? 'Quiz'}', style: TextStyle(color: luxuryGold, fontWeight: FontWeight.bold, fontSize: 18)), 
            backgroundColor: Colors.transparent,
            elevation: 0,
            automaticallyImplyLeading: false, 
            centerTitle: true,
            actions: [
              IconButton(
                icon: Icon(Icons.chat_bubble_rounded, color: luxuryGold),
                tooltip: 'Live Chat',
                onPressed: _openLiveChat,
              ),
              IconButton(
                icon: Icon(
                  _isPaused ? Icons.play_circle_fill_rounded : Icons.pause_circle_filled_rounded, 
                  color: _isPaused ? Colors.greenAccent : Colors.orangeAccent, 
                  size: 28
                ),
                tooltip: _isPaused ? 'Resume Game' : 'Pause Game',
                onPressed: () async {
                  await FirebaseFirestore.instance.collection('lobbies').doc(widget.lobbyCode).update({
                    'isPaused': !_isPaused
                  });
                },
              ),
              IconButton(
                icon: const Icon(Icons.stop_circle_rounded, color: Colors.redAccent, size: 28),
                tooltip: 'End Game Early',
                onPressed: _endQuizEarly,
              ),
              const SizedBox(width: 10),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: IndexedStack(
                    index: _currentTab,
                    children: [
                      _buildQuizTab(),  // Tab 0: The 3D Cards
                      _buildRadarTab(), // Tab 1: Anti-Cheat Alerts
                      _buildPlayerTab(),// Tab 2: Player List
                    ],
                  ),
                ),
                _buildHostDock(),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==========================================================
  // TAB 0: THE LIVE QUIZ VIEW
  // ==========================================================
  Widget _buildQuizTab() {
    var currentQ = _questions[_currentIndex];
    
    // Safely retrieve choices based on question type
    List<dynamic> choices = [];
    int correctIndex = 0;
    
    if (currentQ['type'] == 'true_false') {
      choices = ['True', 'False'];
      correctIndex = (currentQ['isTrue'] == true) ? 0 : 1;
    } else if (currentQ['type'] == 'identification' || currentQ['type'] == 'fill_in_blank') {
      choices = ['[ Identification Question ]\nAnswer: ${currentQ['answer'] ?? currentQ['correctAnswer']}'];
      correctIndex = 0;
    } else {
      choices = currentQ['choices'] ?? [];
      correctIndex = currentQ['correctIndex'] ?? 0;
    }

    double progress = (_currentIndex + 1) / _questions.length;

    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isPaused)
            Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.orange, borderRadius: BorderRadius.circular(15)),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.pause_circle_filled, color: Colors.white),
                  SizedBox(width: 10),
                  Text('GAME PAUSED BY HOST', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 2)),
                ],
              ),
            ),

          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progress, 
                    minHeight: 12, 
                    backgroundColor: luxuryGold.withOpacity(0.3), 
                    valueColor: AlwaysStoppedAnimation<Color>(luxuryGold), 
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: _timeLeft <= 5 ? Colors.redAccent : luxuryGold.withOpacity(0.2), 
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _timeLeft <= 5 ? Colors.transparent : luxuryGold.withOpacity(0.5))
                ),
                child: Text('$_timeLeft s', style: TextStyle(color: _timeLeft <= 5 ? Colors.white : luxuryGold, fontWeight: FontWeight.bold, fontSize: 20)), 
              )
            ],
          ),
          const SizedBox(height: 30),
          
          // --- LUXURY GOLD QUESTION CARD ---
          Expanded(
            flex: 1,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [luxuryGold, lightGold, luxuryGold],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(25), 
                boxShadow: [
                  BoxShadow(color: luxuryGold.withOpacity(0.4), blurRadius: 15, offset: const Offset(0, 5)),
                  BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))
                ]
              ),
              child: Center(
                child: SingleChildScrollView(
                  child: Text(
                    currentQ['question'], 
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: mahoganyRed), 
                    textAlign: TextAlign.center
                  ),
                )
              ),
            ),
          ),
          const SizedBox(height: 30),
          
          Expanded(
            flex: 2,
            child: choices.length == 1 
              // Display format for Identification questions
              ? Center(
                  child: _FlipChoiceCard(
                    choiceText: choices[0],
                    isCorrect: true,
                    showAnswer: _showAnswer,
                    luxuryGold: luxuryGold,
                    lightGold: lightGold,
                    mahoganyRed: mahoganyRed,
                  ),
                )
              // Display format for Multiple Choice / True False
              : GridView.builder(
                  physics: const NeverScrollableScrollPhysics(), 
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 15, mainAxisSpacing: 15, childAspectRatio: 1.5),
                  itemCount: choices.length,
                  itemBuilder: (context, index) {
                    return _FlipChoiceCard(
                      choiceText: choices[index].toString(),
                      isCorrect: index == correctIndex,
                      showAnswer: _showAnswer,
                      luxuryGold: luxuryGold,
                      lightGold: lightGold,
                      mahoganyRed: mahoganyRed,
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // TAB 1: THE LIVE RADAR (ANTI-CHEAT ALERTS)
  // ==========================================================
  Widget _buildRadarTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('lobbies')
          .doc(widget.lobbyCode)
          .collection('messages')
          .orderBy('timestamp', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator(color: luxuryGold));
        }
        
        final messages = snapshot.data?.docs ?? [];
        
        if (messages.isEmpty) {
          return Center(
            child: Text('Monitoring for activity...', style: TextStyle(color: luxuryGold.withOpacity(0.5), fontStyle: FontStyle.italic)),
          );
        }

        return ListView.builder(
          reverse: true, 
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          physics: const BouncingScrollPhysics(),
          itemCount: messages.length,
          itemBuilder: (context, index) {
            var msg = messages[index].data() as Map<String, dynamic>;
            bool isSystemAlert = msg['sender'] == 'SYSTEM'; 
            bool isAntiCheat = msg['text'].toString().contains('ANTI-CHEAT');

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isAntiCheat ? Colors.red[900]!.withOpacity(0.9) : Colors.white.withOpacity(0.05), 
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: isAntiCheat ? Colors.redAccent : (isSystemAlert ? Colors.orange : luxuryGold.withOpacity(0.3)), 
                  width: isAntiCheat ? 2 : 1
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    isAntiCheat ? Icons.warning_amber_rounded : (isSystemAlert ? Icons.info_outline : Icons.person_rounded), 
                    color: isAntiCheat ? Colors.white : (isSystemAlert ? Colors.orange : luxuryGold),
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          msg['sender'], 
                          style: TextStyle(
                            fontSize: 12, 
                            fontWeight: FontWeight.bold, 
                            color: isAntiCheat ? Colors.white70 : (isSystemAlert ? Colors.orange : luxuryGold)
                          )
                        ),
                        const SizedBox(height: 4),
                        Text(
                          msg['text'], 
                          style: TextStyle(
                            fontSize: 15, 
                            color: isAntiCheat ? Colors.white : Colors.white70, 
                            fontWeight: isAntiCheat ? FontWeight.bold : FontWeight.w500
                          )
                        ), 
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================================
  // TAB 2: ROSTER (WHO IS IN THE LOBBY)
  // ==========================================================
  Widget _buildPlayerTab() {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('lobbies').doc(widget.lobbyCode).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

        var lobbyData = snapshot.data!.data() as Map<String, dynamic>?;
        List<dynamic> players = lobbyData?['players'] ?? [];

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ACTIVE PLAYERS (${players.length})', style: TextStyle(color: luxuryGold.withOpacity(0.5), fontWeight: FontWeight.bold, letterSpacing: 1.5)),
              const SizedBox(height: 15),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: players.map((player) {
                  return Chip(
                    avatar: CircleAvatar(
                      backgroundColor: mahoganyRed,
                      child: Icon(Icons.person, size: 14, color: luxuryGold),
                    ),
                    label: Text(player, style: TextStyle(fontWeight: FontWeight.bold, color: mahoganyRed, fontSize: 14)),
                    backgroundColor: luxuryGold,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide.none),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================================================
  // THE PREMIUM BOTTOM DOCK
  // ==========================================================
  Widget _buildHostDock() {
    return Container(
      margin: const EdgeInsets.only(left: 20, right: 20, bottom: 20),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: luxuryGold.withOpacity(0.3), width: 1.5),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 20, spreadRadius: 5)]
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildDockIcon(0, Icons.gamepad_rounded, 'Live Quiz'),
          _buildDockIcon(1, Icons.radar_rounded, 'Radar'),
          _buildDockIcon(2, Icons.people_alt_rounded, 'Players'),
        ],
      ),
    );
  }

  Widget _buildDockIcon(int index, IconData icon, String label) {
    bool isSelected = _currentTab == index;
    return GestureDetector(
      onTap: () => setState(() => _currentTab = index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? luxuryGold : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? mahoganyRed : luxuryGold.withOpacity(0.5), size: 20),
            if (isSelected) ...[
              const SizedBox(width: 8),
              Text(label, style: TextStyle(color: mahoganyRed, fontWeight: FontWeight.bold, fontSize: 14)),
            ]
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// --- 3D FLIP CARD WIDGET WITH LUXURY STYLING ---
// ============================================================================
class _FlipChoiceCard extends StatelessWidget {
  final String choiceText;
  final bool isCorrect;
  final bool showAnswer;
  final Color luxuryGold;
  final Color lightGold;
  final Color mahoganyRed;

  const _FlipChoiceCard({
    required this.choiceText,
    required this.isCorrect,
    required this.showAnswer,
    required this.luxuryGold,
    required this.lightGold,
    required this.mahoganyRed,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder(
      tween: Tween<double>(begin: 0, end: showAnswer ? 1 : 0),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutBack, 
      builder: (context, double value, child) {
        
        bool isFront = value < 0.5;
        double angle = value * math.pi;

        return Transform(
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001) 
            ..rotateY(angle),
          alignment: Alignment.center,
          child: isFront 
            ? _buildFrontCard() 
            : Transform(
                transform: Matrix4.identity()..rotateY(math.pi),
                alignment: Alignment.center,
                child: _buildBackCard(),
              ),
        );
      },
    );
  }

  Widget _buildFrontCard() {
    return Container(
      decoration: BoxDecoration(
        color: luxuryGold,
        border: Border.all(color: lightGold, width: 2),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(15.0),
          child: Text(
            choiceText, 
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: mahoganyRed), 
            textAlign: TextAlign.center
          ),
        ),
      ),
    );
  }

  Widget _buildBackCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: isCorrect 
                ? Colors.greenAccent.withOpacity(0.2) 
                : Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isCorrect ? Colors.greenAccent.withOpacity(0.5) : Colors.white.withOpacity(0.1), 
              width: 2
            ),
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(15.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isCorrect ? Icons.check_circle_outline_rounded : Icons.cancel_outlined,
                    color: isCorrect ? Colors.greenAccent : Colors.white38,
                    size: 32,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    choiceText, 
                    style: TextStyle(
                      fontSize: 18, 
                      fontWeight: FontWeight.bold, 
                      color: isCorrect ? Colors.white : Colors.white38
                    ), 
                    textAlign: TextAlign.center
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// --- IN-GAME CHAT BOTTOM SHEET WIDGET ---
// ============================================================================
class _LiveChatSheet extends StatefulWidget {
  final String lobbyCode;
  final String userName;
  final bool isHost;
  final Color mahoganyRed;
  final Color sheetBg;

  const _LiveChatSheet({
    required this.lobbyCode,
    required this.userName,
    required this.isHost,
    required this.mahoganyRed,
    required this.sheetBg,
  });

  @override
  State<_LiveChatSheet> createState() => _LiveChatSheetState();
}

class _LiveChatSheetState extends State<_LiveChatSheet> {
  final _messageController = TextEditingController();

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    _messageController.clear();
    await FirebaseFirestore.instance
        .collection('lobbies')
        .doc(widget.lobbyCode)
        .collection('messages')
        .add({
      'text': text,
      'sender': widget.userName,
      'isHost': widget.isHost,
      'isEdited': false,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _editMessage(String docId, String currentText) async {
    final editController = TextEditingController(text: currentText);
    
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: widget.sheetBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Edit Message', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87)),
        content: TextField(
          controller: editController,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(color: Colors.black87),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.black54)),
          ),
          ElevatedButton(
            onPressed: () async {
              final newText = editController.text.trim();
              if (newText.isNotEmpty && newText != currentText) {
                await FirebaseFirestore.instance
                    .collection('lobbies')
                    .doc(widget.lobbyCode)
                    .collection('messages')
                    .doc(docId)
                    .update({
                  'text': newText,
                  'isEdited': true, 
                });
              }
              if (mounted) Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: widget.mahoganyRed, foregroundColor: Colors.white),
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteMessage(String docId) async {
    await FirebaseFirestore.instance
        .collection('lobbies')
        .doc(widget.lobbyCode)
        .collection('messages')
        .doc(docId)
        .delete();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.only(top: 10, bottom: 5),
          child: Container(
            width: 50,
            height: 5,
            decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(10)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.chat_bubble_outline_rounded, color: widget.mahoganyRed),
                  const SizedBox(width: 8),
                  const Text('Live Class Chat', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.black54),
                onPressed: () => Navigator.pop(context),
              )
            ],
          ),
        ),
        Container(height: 1, color: Colors.black12),
        
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('lobbies')
                .doc(widget.lobbyCode)
                .collection('messages')
                .orderBy('timestamp', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: Colors.black26));
              }
              
              final messages = snapshot.data?.docs ?? [];
              
              if (messages.isEmpty) {
                return const Center(
                  child: Text('No messages yet. Ask a question!\n(Long-press your messages to edit)', textAlign: TextAlign.center, style: TextStyle(color: Colors.black38, fontStyle: FontStyle.italic)),
                );
              }

              return ListView.builder(
                reverse: true, 
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                physics: const BouncingScrollPhysics(),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  var docId = messages[index].id;
                  var msg = messages[index].data() as Map<String, dynamic>;
                  
                  bool isMe = msg['sender'] == widget.userName;
                  bool senderIsHost = msg['isHost'] ?? false;
                  bool isEdited = msg['isEdited'] ?? false;

                  return Align(
                    alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                    child: GestureDetector(
                      onLongPress: isMe ? () {
                        showModalBottomSheet(
                          context: context,
                          backgroundColor: widget.sheetBg,
                          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                          builder: (context) => SafeArea(
                            child: Wrap(
                              children: [
                                ListTile(
                                  leading: const Icon(Icons.edit_rounded, color: Colors.blue),
                                  title: const Text('Edit Message', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                                  onTap: () {
                                    Navigator.pop(context);
                                    _editMessage(docId, msg['text']);
                                  },
                                ),
                                ListTile(
                                  leading: const Icon(Icons.delete_rounded, color: Colors.redAccent),
                                  title: const Text('Delete Message', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                                  onTap: () {
                                    Navigator.pop(context);
                                    _deleteMessage(docId);
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      } : null,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                        decoration: BoxDecoration(
                          color: isMe ? widget.mahoganyRed : Colors.white,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(15),
                            topRight: const Radius.circular(15),
                            bottomLeft: isMe ? const Radius.circular(15) : const Radius.circular(0),
                            bottomRight: isMe ? const Radius.circular(0) : const Radius.circular(15),
                          ),
                          border: isMe ? null : Border.all(color: senderIsHost ? widget.mahoganyRed : Colors.black12, width: senderIsHost ? 2 : 1),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5, offset: const Offset(0, 2))],
                        ),
                        child: Column(
                          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: [
                            if (!isMe)
                              Text(
                                senderIsHost ? '${msg['sender']} (Host)' : msg['sender'], 
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: senderIsHost ? widget.mahoganyRed : Colors.black54)
                              ),
                            if (!isMe) const SizedBox(height: 4),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Flexible(
                                  child: Text(
                                    msg['text'], 
                                    style: TextStyle(fontSize: 15, color: isMe ? Colors.white : Colors.black87, fontWeight: FontWeight.w500)
                                  ),
                                ),
                                if (isEdited) ...[
                                  const SizedBox(width: 6),
                                  Text('(edited)', style: TextStyle(fontSize: 10, color: isMe ? Colors.white60 : Colors.black38, fontStyle: FontStyle.italic)),
                                ]
                              ],
                            ), 
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        
        Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, -2))]
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(color: Colors.black87, fontSize: 15), 
                  decoration: InputDecoration(
                    hintText: 'Type a message...',
                    hintStyle: const TextStyle(color: Colors.black38, fontSize: 15),
                    filled: true,
                    fillColor: Colors.black.withOpacity(0.04),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(25), borderSide: BorderSide.none),
                  ),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                decoration: BoxDecoration(color: widget.mahoganyRed, shape: BoxShape.circle),
                child: IconButton(
                  icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                  onPressed: _sendMessage,
                ),
              )
            ],
          ),
        )
      ],
    );
  }
}