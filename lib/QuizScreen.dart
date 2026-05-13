import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:confetti/confetti.dart';
import 'dart:async';

class QuizScreen extends StatefulWidget {
  final String lobbyCode;
  
  const QuizScreen({super.key, required this.lobbyCode});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> with WidgetsBindingObserver {
  List<dynamic> _questions = [];
  bool _isLoading = true;
  
  String? _deckId;
  String? _deckTitle;
  
  int _currentIndex = 0;
  int _score = 0;
  bool _answered = false;
  int? _selectedChoiceIndex;

  final List<Map<String, dynamic>> _detailedResults = [];

  // --- ANTI-CHEAT TRACKERS ---
  int _tabSwitches = 0;
  bool _isAway = false; 
  late DateTime _questionStartTime;
  DateTime? _timeLeftApp;

  // --- Fill-in-the-blank Controller ---
  final _fillBlankController = TextEditingController();

  late ConfettiController _confettiController;
  Timer? _timer;
  
  int _questionDuration = 15; 
  int _timeLeft = 15;
  bool _isPaused = false; 
  
  late String _currentUserName;

  // --- PREMIUM LUXURY PALETTE ---
  final Color mahoganyRed = const Color.fromARGB(255, 8, 44, 27); // Dark Background
  final Color beigeBg = const Color.fromARGB(255, 235, 232, 225);
  final Color luxuryGold = const Color(0xFFD4AF37); // Rich Gold
  final Color lightGold = const Color(0xFFFFE58F);  // Shine effect

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this); 
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
    
    final user = FirebaseAuth.instance.currentUser;
    if (user?.displayName != null && user!.displayName!.isNotEmpty) {
      _currentUserName = user.displayName!.toUpperCase();
    } else {
      _currentUserName = user?.email?.split('@').first.toUpperCase() ?? 'PLAYER';
    }

    _loadQuestions(); 
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this); 
    _timer?.cancel();
    _confettiController.dispose();
    _fillBlankController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      if (!_isAway) {
        _isAway = true;
        _timeLeftApp = DateTime.now(); 
        if (mounted) {
          setState(() {
            _tabSwitches++;
          });
        }
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_isAway && _timeLeftApp != null) {
        _isAway = false;
        
        int secondsAway = DateTime.now().difference(_timeLeftApp!).inSeconds;
        
        FirebaseFirestore.instance
            .collection('lobbies')
            .doc(widget.lobbyCode)
            .collection('messages')
            .add({
          'text': '⚠️ ANTI-CHEAT: $_currentUserName left the app for $secondsAway seconds.',
          'sender': 'SYSTEM',
          'isHost': true, 
          'timestamp': FieldValue.serverTimestamp(),
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('⚠️ WARNING: You left the app for $secondsAway seconds. This has been reported to the host.', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 4),
            )
          );
        }
      }
    }
  }

  Future<void> _loadQuestions() async {
    try {
      var lobbyDoc = await FirebaseFirestore.instance.collection('lobbies').doc(widget.lobbyCode).get();
      _deckId = lobbyDoc.data()?['deckId'];
      _questionDuration = lobbyDoc.data()?['questionDuration'] ?? 15;
      
      var deckDoc = await FirebaseFirestore.instance.collection('decks').doc(_deckId).get();
      _deckTitle = deckDoc.data()?['title']; 
      
      if (mounted) {
        setState(() {
          _questions = deckDoc.data()?['questions'] ?? [];
          _questions.shuffle(); 
          _isLoading = false;
        });
      }
      
      if (_questions.isNotEmpty) {
        _startTimer(); 
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _startTimer() {
    _timeLeft = _questionDuration; 
    _questionStartTime = DateTime.now(); 
    _fillBlankController.clear(); 
    _timer?.cancel();
    
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_isPaused) {
        _questionStartTime = _questionStartTime.add(const Duration(seconds: 1));
        return; 
      }

      if (_timeLeft > 0) {
        setState(() => _timeLeft--);
      } else {
        timer.cancel();
        
        if (!_answered) {
          setState(() {
            _answered = true;
            _selectedChoiceIndex = -1; 
            
            var currentQ = _questions[_currentIndex];
            String qType = currentQ['type'] ?? 'multiple_choice';
            String correctAns = '';

            if (qType == 'identification' || qType == 'fill_in_blank') {
              correctAns = currentQ['answer'] ?? currentQ['correctAnswer'] ?? '';
            } else if (qType == 'true_false') {
              correctAns = (currentQ['isTrue'] == true) ? 'True' : 'False';
            } else {
              List choices = currentQ['choices'] ?? [];
              int cIdx = currentQ['correctIndex'] ?? 0;
              if (choices.isNotEmpty && cIdx < choices.length) {
                correctAns = choices[cIdx].toString();
              }
            }

            _detailedResults.add({
              'question': currentQ['question'] ?? 'Unknown Question',
              'selected': 'Time Ran Out',
              'correct': correctAns,
              'isCorrect': false,
              'timeTaken': _questionDuration,
              'flag': 'Timeout', 
            });
          });
        }

        Future.delayed(const Duration(seconds: 2), () {
          if (!mounted) return;
          if (_currentIndex < _questions.length - 1) {
            setState(() {
              _currentIndex++;
              _answered = false;
              _selectedChoiceIndex = null;
            });
            _startTimer(); 
          } else {
            _finishQuizAndSave(); 
          }
        });
      }
    });
  }

  void _submitAnswer(int selectedIndex, int correctIndex, List<dynamic> choices) {
    if (_answered || _isPaused) return; 
    
    double timeTaken = DateTime.now().difference(_questionStartTime).inMilliseconds / 1000.0;
    String behaviorFlag = 'Normal';
    if (timeTaken < 1.5) behaviorFlag = 'Suspiciously Fast (${timeTaken.toStringAsFixed(1)}s)';

    setState(() {
      _answered = true;
      _selectedChoiceIndex = selectedIndex;
      bool isCorrect = selectedIndex == correctIndex;
      
      if (isCorrect) _score++; 

      _detailedResults.add({
        'question': _questions[_currentIndex]['question'],
        'selected': choices[selectedIndex], 
        'correct': choices[correctIndex],
        'isCorrect': isCorrect,
        'timeTaken': timeTaken,
        'flag': behaviorFlag,
      });
    });
  }

  void _submitFillInBlank(String typedAnswer, String correctAnswer) {
    if (_answered || _isPaused) return;
    
    double timeTaken = DateTime.now().difference(_questionStartTime).inMilliseconds / 1000.0;
    String behaviorFlag = 'Normal';
    if (timeTaken < 1.5) behaviorFlag = 'Suspiciously Fast (${timeTaken.toStringAsFixed(1)}s)';

    setState(() {
      _answered = true;
      bool isCorrect = typedAnswer.trim().toLowerCase() == correctAnswer.trim().toLowerCase();
      if (isCorrect) _score++;

      _detailedResults.add({
        'question': _questions[_currentIndex]['question'],
        'selected': typedAnswer.isEmpty ? 'Left Blank' : typedAnswer,
        'correct': correctAnswer,
        'isCorrect': isCorrect,
        'timeTaken': timeTaken,
        'flag': behaviorFlag,
      });
    });
  }

  Future<void> _finishQuizAndSave() async {
    final user = FirebaseAuth.instance.currentUser;
    
    if (user != null && _deckId != null) {
      await FirebaseFirestore.instance.collection('history').add({
        'userId': user.uid,
        'playerName': _currentUserName, 
        'deckId': _deckId,
        'deckTitle': _deckTitle ?? 'Unknown Quiz',
        'score': _score,
        'totalQuestions': _questions.length,
        'detailedResults': _detailedResults, 
        'tabSwitches': _tabSwitches, 
        'timestamp': FieldValue.serverTimestamp(),
      });
    }

    _confettiController.play(); 
    
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Stack(
        alignment: Alignment.center,
        children: [
          Dialog(
            backgroundColor: beigeBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
            child: Container(
              padding: const EdgeInsets.all(20),
              width: double.infinity,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Quiz Complete! 🎉', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87)),
                  const SizedBox(height: 10),
                  
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 30),
                    decoration: BoxDecoration(
                      color: luxuryGold.withOpacity(0.2), // Updated to Gold
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: luxuryGold)
                    ),
                    child: Column(
                      children: [
                        const Text('Accuracy', style: TextStyle(fontSize: 14, color: Colors.black54, fontWeight: FontWeight.bold)),
                        Text('${((_score / _questions.length) * 100).round()}%', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: mahoganyRed)),
                        Text('$_score out of ${_questions.length} correct', style: const TextStyle(fontSize: 14, color: Colors.black87, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 20),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Mistake Analysis', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                  ),
                  const SizedBox(height: 10),
                  
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _detailedResults.length,
                      itemBuilder: (context, index) {
                        final result = _detailedResults[index];
                        final bool isCorrect = result['isCorrect'];
                        final String flag = result['flag'] ?? 'Normal';
                        
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isCorrect ? Colors.green.withOpacity(0.3) : Colors.red.withOpacity(0.3)),
                            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(isCorrect ? Icons.check_circle : Icons.cancel, color: isCorrect ? Colors.green : Colors.red, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(result['question'], style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87))),
                                ],
                              ),
                              if (!isCorrect) ...[
                                const SizedBox(height: 8),
                                Padding(
                                  padding: const EdgeInsets.only(left: 28.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('You answered: ${result['selected']}', style: TextStyle(color: Colors.red[700], fontSize: 13, fontWeight: FontWeight.w600)),
                                      Text('Correct answer: ${result['correct']}', style: const TextStyle(color: Colors.green, fontSize: 13, fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                              ],
                              if (flag != 'Normal' && flag != 'Timeout')
                                Padding(
                                  padding: const EdgeInsets.only(left: 28.0, top: 4.0),
                                  child: Text('⚠️ $flag', style: const TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold)),
                                )
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context); 
                        Navigator.pop(context); 
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: luxuryGold, // Updated to Gold
                        foregroundColor: mahoganyRed, 
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))
                      ),
                      child: const Text('Back to Hub', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                  )
                ],
              ),
            ),
          ),
          ConfettiWidget(
            confettiController: _confettiController,
            blastDirectionality: BlastDirectionality.explosive,
            shouldLoop: false,
            colors: [luxuryGold, lightGold, Colors.white], // Changed confetti colors
          ),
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
            color: beigeBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, -5))],
          ),
          child: _LiveChatSheet(
            lobbyCode: widget.lobbyCode,
            userName: _currentUserName,
            mahoganyRed: mahoganyRed,
            beigeBg: beigeBg,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return Scaffold(backgroundColor: mahoganyRed, body: Center(child: CircularProgressIndicator(color: luxuryGold)));
    if (_questions.isEmpty) return Scaffold(backgroundColor: mahoganyRed, body: Center(child: Text('No questions found.', style: TextStyle(color: luxuryGold))));

    var currentQ = _questions[_currentIndex];
    String qType = currentQ['type'] ?? 'multiple_choice'; 
    double progress = (_currentIndex + 1) / _questions.length;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('lobbies').doc(widget.lobbyCode).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data!.exists) {
          _isPaused = (snapshot.data!.data() as Map<String, dynamic>)['isPaused'] ?? false;
        }

        return Scaffold(
          backgroundColor: mahoganyRed, 
          appBar: AppBar(
            title: Text('Question ${_currentIndex + 1} of ${_questions.length}', style: TextStyle(color: luxuryGold, fontWeight: FontWeight.bold)),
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
              const SizedBox(width: 10),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.all(16.0),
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

                // PROGRESS BAR & TIMER
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: progress, 
                          minHeight: 10, 
                          backgroundColor: luxuryGold.withOpacity(0.2), 
                          valueColor: AlwaysStoppedAnimation<Color>(luxuryGold), 
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: _timeLeft <= 5 ? Colors.redAccent : luxuryGold.withOpacity(0.2), 
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _timeLeft <= 5 ? Colors.transparent : luxuryGold.withOpacity(0.5))
                      ),
                      child: Text('$_timeLeft s', style: TextStyle(color: _timeLeft <= 5 ? Colors.white : luxuryGold, fontWeight: FontWeight.bold, fontSize: 16)), 
                    )
                  ],
                ),
                const SizedBox(height: 20),
                
                // --- THE LUXURY GOLD MAIN QUESTION CARD ---
                Expanded(
                  flex: 1,
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [luxuryGold, lightGold, luxuryGold], // Metallic shine effect
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20), 
                      boxShadow: [
                        BoxShadow(color: luxuryGold.withOpacity(0.4), blurRadius: 15, offset: const Offset(0, 5)), // Gold glow
                        BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 10, offset: const Offset(0, 5))  // Depth shadow
                      ]
                    ),
                    child: Center(
                      child: SingleChildScrollView(
                        child: Text(
                          currentQ['question'] ?? 'No question provided.', 
                          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: mahoganyRed), // Dark text on gold
                          textAlign: TextAlign.center
                        ),
                      )
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                
                // DYNAMIC UI
                Expanded(
                  flex: 2,
                  child: (qType == 'identification' || qType == 'fill_in_blank') 
                    ? _buildFillInBlankUI(currentQ) 
                    : _buildMultipleChoiceUI(currentQ),
                ),
              ],
            ),
          ),
        );
      }
    );
  }

  // --- UI COMPONENT: MULTIPLE CHOICE & TRUE/FALSE ---
  Widget _buildMultipleChoiceUI(Map<String, dynamic> currentQ) {
    List<dynamic> choices = [];
    int correctIndex = 0;

    if (currentQ['type'] == 'true_false') {
      choices = ['True', 'False'];
      correctIndex = (currentQ['isTrue'] == true) ? 0 : 1;
    } else {
      choices = currentQ['choices'] ?? [];
      correctIndex = currentQ['correctIndex'] ?? 0;
    }

    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(), 
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.3),
      itemCount: choices.length,
      itemBuilder: (context, index) {
        
        Color cardColor; 
        Color textColor; 
        Color borderColor = Colors.transparent;
        
        if (_answered) {
          if (index == correctIndex) {
            cardColor = Colors.green[700]!; 
            textColor = Colors.white;
            borderColor = Colors.greenAccent;
          } else if (index == _selectedChoiceIndex) {
            cardColor = Colors.red[900]!; 
            textColor = Colors.white;
            borderColor = Colors.redAccent;
          } else {
            cardColor = mahoganyRed.withOpacity(0.5); 
            textColor = Colors.white38;
            borderColor = Colors.black12;
          }
        } else {
          // --- LUXURY UNSELECTED BUTTONS ---
          cardColor = luxuryGold; 
          textColor = mahoganyRed; // Dark text contrasts well with solid gold
          borderColor = lightGold; 
        }

        return GestureDetector(
          onTap: () => _submitAnswer(index, correctIndex, choices),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor, width: 2),
              boxShadow: _answered ? [] : [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 6, offset: const Offset(0, 4))],
            ),
            child: Stack(
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0), 
                    child: Text(
                      choices[index].toString(), 
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textColor), 
                      textAlign: TextAlign.center
                    )
                  )
                ),
                if (_answered && index == correctIndex)
                  const Positioned(top: 10, right: 10, child: Icon(Icons.check_circle, color: Colors.white, size: 24)),
                if (_answered && index == _selectedChoiceIndex && index != correctIndex)
                  const Positioned(top: 10, right: 10, child: Icon(Icons.cancel, color: Colors.white, size: 24)),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- UI COMPONENT: IDENTIFICATION ---
  Widget _buildFillInBlankUI(Map<String, dynamic> currentQ) {
    String correctAns = currentQ['answer'] ?? currentQ['correctAnswer'] ?? '';

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TextField(
          controller: _fillBlankController,
          enabled: !_answered,
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: luxuryGold),
          textAlign: TextAlign.center,
          decoration: InputDecoration(
            hintText: 'Type your answer...',
            hintStyle: TextStyle(color: luxuryGold.withOpacity(0.3), fontSize: 20),
            filled: true,
            fillColor: Colors.black.withOpacity(0.3),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: luxuryGold.withOpacity(0.5), width: 1)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: luxuryGold, width: 2)),
            contentPadding: const EdgeInsets.symmetric(vertical: 25, horizontal: 20),
          ),
          onSubmitted: (_) {
            if (!_answered) _submitFillInBlank(_fillBlankController.text, correctAns);
          },
        ),
        const SizedBox(height: 20),
        
        if (!_answered)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => _submitFillInBlank(_fillBlankController.text, correctAns),
              style: ElevatedButton.styleFrom(
                backgroundColor: luxuryGold, // Luxury gold submit button
                foregroundColor: mahoganyRed,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                elevation: 5,
                shadowColor: luxuryGold.withOpacity(0.5)
              ),
              child: const Text('SUBMIT ANSWER', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, letterSpacing: 1.5)),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: (_detailedResults.last['isCorrect'] as bool) ? Colors.green[700] : Colors.red[900],
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: luxuryGold, width: 1.5) // Added gold border around result
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon((_detailedResults.last['isCorrect'] as bool) ? Icons.check_circle : Icons.cancel, color: Colors.white, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    (_detailedResults.last['isCorrect'] as bool) ? 'CORRECT!' : 'INCORRECT. Answer was: $correctAns',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                )
              ],
            ),
          )
      ],
    );
  }
}

// ============================================================================
// --- LIVE CHAT WIDGET ---
// ============================================================================
class _LiveChatSheet extends StatefulWidget {
  final String lobbyCode;
  final String userName;
  final Color mahoganyRed;
  final Color beigeBg;

  const _LiveChatSheet({
    required this.lobbyCode,
    required this.userName,
    required this.mahoganyRed,
    required this.beigeBg,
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
      'isHost': false, 
      'timestamp': FieldValue.serverTimestamp(),
    });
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
                  child: Text('No messages yet. Ask a question!', style: TextStyle(color: Colors.black38, fontStyle: FontStyle.italic)),
                );
              }

              return ListView.builder(
                reverse: true, 
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                physics: const BouncingScrollPhysics(),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  var msg = messages[index].data() as Map<String, dynamic>;
                  bool isMe = msg['sender'] == widget.userName;
                  bool senderIsHost = msg['isHost'] ?? false;
                  bool isSystemAlert = msg['sender'] == 'SYSTEM'; 

                  return Align(
                    alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                      decoration: BoxDecoration(
                        color: isSystemAlert ? Colors.red[50] : (isMe ? widget.mahoganyRed : Colors.white), 
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(15),
                          topRight: const Radius.circular(15),
                          bottomLeft: isMe ? const Radius.circular(15) : const Radius.circular(0),
                          bottomRight: isMe ? const Radius.circular(0) : const Radius.circular(15),
                        ),
                        border: isMe ? null : Border.all(
                          color: isSystemAlert ? Colors.red : (senderIsHost ? widget.mahoganyRed : Colors.black12), 
                          width: senderIsHost || isSystemAlert ? 2 : 1
                        ),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5, offset: const Offset(0, 2))],
                      ),
                      child: Column(
                        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                        children: [
                          if (!isMe)
                            Text(
                              senderIsHost ? '${msg['sender']} (Host)' : msg['sender'], 
                              style: TextStyle(
                                fontSize: 10, 
                                fontWeight: FontWeight.bold, 
                                color: isSystemAlert ? Colors.red : (senderIsHost ? widget.mahoganyRed : Colors.black54)
                              )
                            ),
                          if (!isMe) const SizedBox(height: 4),
                          Text(
                            msg['text'], 
                            style: TextStyle(
                              fontSize: 15, 
                              color: isSystemAlert ? Colors.red[900] : (isMe ? Colors.white : Colors.black87), 
                              fontWeight: isSystemAlert ? FontWeight.bold : FontWeight.w500
                            )
                          ), 
                        ],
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