import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';
import 'dart:ui'; 
import 'LobbyScreen.dart';
import 'CreateDeck.dart';
import 'HostDashboard.dart'; 
import 'QuizScreen.dart'; 

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0; 
  final _joinCodeController = TextEditingController();
  bool _isJoining = false;

  // --- PREMIUM LUXURY PALETTE ---
  final Color backgroundColor = const Color.fromARGB(255, 8, 44, 27); 
  final Color accentColor = const Color(0xFFD4AF37); 
  final Color cardColor = const Color(0xFF1A1A1A).withOpacity(0.65); 
  final Color inputFillColor = const Color(0xFF262626).withOpacity(0.8); 

  User? get user => FirebaseAuth.instance.currentUser;

  String get _userName {
    if (user?.displayName != null && user!.displayName!.isNotEmpty) {
      return user!.displayName!.toUpperCase();
    }
    return user?.email?.split('@').first.toUpperCase() ?? 'PLAYER';
  }

  String _getGreeting() {
    var hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning,';
    if (hour < 17) return 'Good Afternoon,';
    return 'Good Evening,';
  }

  Future<void> _handleRefresh() async {
    await Future.delayed(const Duration(seconds: 1));
    setState(() {}); 
  }

  Future<void> _editDisplayName() async {
    final nameController = TextEditingController(text: user?.displayName ?? '');
    
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A), 
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: accentColor.withOpacity(0.3))),
          title: const Text('Change Display Name', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), 
          content: TextField(
            controller: nameController,
            textCapitalization: TextCapitalization.words,
            style: const TextStyle(color: Colors.white), 
            maxLength: 15,
            decoration: InputDecoration(
              hintText: 'Enter new name',
              hintStyle: const TextStyle(color: Colors.white54),
              filled: true,
              fillColor: const Color(0xFF262626),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: accentColor, width: 2)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.white12)),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              onPressed: () async {
                final newName = nameController.text.trim();
                if (newName.isNotEmpty) {
                  await user?.updateDisplayName(newName);
                  await user?.reload(); 
                  setState(() {}); 
                  if (mounted) Navigator.pop(context);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: accentColor, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              child: const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      }
    );
  }

  Future<void> _changePassword() async {
    final passwordController = TextEditingController();
    bool isUpdating = false;

    await showDialog(
      context: context,
      barrierDismissible: false, 
      builder: (context) {
        return StatefulBuilder( 
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1A1A1A), 
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: accentColor.withOpacity(0.3))),
              title: const Text('Change Password', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), 
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Enter a new password (min. 6 characters).', style: TextStyle(color: Colors.white70, fontSize: 14)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: passwordController,
                    obscureText: true, 
                    style: const TextStyle(color: Colors.white), 
                    decoration: InputDecoration(
                      hintText: 'New Password',
                      hintStyle: const TextStyle(color: Colors.white54),
                      filled: true,
                      fillColor: const Color(0xFF262626),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: accentColor, width: 2)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.white12)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isUpdating ? null : () => Navigator.pop(context),
                  child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  onPressed: isUpdating ? null : () async {
                    final newPass = passwordController.text.trim();
                    if (newPass.length < 6) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password must be at least 6 characters.', style: TextStyle(color: Colors.white)), backgroundColor: Colors.redAccent));
                      return;
                    }

                    setState(() => isUpdating = true);

                    try {
                      await user?.updatePassword(newPass);
                      if (mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Password updated successfully.', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)), 
                            backgroundColor: accentColor
                          )
                        );
                      }
                    } on FirebaseAuthException catch (e) {
                      setState(() => isUpdating = false);
                      String errorMessage = 'Failed to update password.';
                      
                      if (e.code == 'requires-recent-login') {
                        errorMessage = 'Security: Please log out and log back in to change your password.';
                      } else if (e.message != null) {
                        errorMessage = e.message!;
                      }
                      
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage, style: const TextStyle(color: Colors.white)), backgroundColor: Colors.redAccent));
                      }
                    } catch (e) {
                      setState(() => isUpdating = false);
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('An unexpected error occurred.', style: TextStyle(color: Colors.white)), backgroundColor: Colors.redAccent));
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: accentColor, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                  child: isUpdating 
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                      : const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            );
          }
        );
      }
    );
  }

  Future<void> _deleteDeck(String deckId, String deckTitle) async {
    bool confirmDelete = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: accentColor.withOpacity(0.2))),
        title: const Text('Delete Quiz?', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), 
        content: Text('Are you sure you want to permanently delete "$deckTitle"? This cannot be undone.', style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red[900], foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ?? false;

    if (confirmDelete) {
      await FirebaseFirestore.instance.collection('decks').doc(deckId).delete();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Quiz deleted.'), backgroundColor: Colors.redAccent));
    }
  }

  Future<void> _deleteHistoryRecord(String docId) async {
    bool confirmDelete = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: accentColor.withOpacity(0.2))),
        title: const Text('Remove from History?', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), 
        content: const Text('Are you sure you want to delete this quiz attempt from your records?', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red[900], foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: const Text('Remove'),
          ),
        ],
      ),
    ) ?? false;

    if (confirmDelete) {
      await FirebaseFirestore.instance.collection('history').doc(docId).delete();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Attempt removed from history.'), backgroundColor: Colors.redAccent));
    }
  }
  
  Future<void> _startSoloPractice(String deckId, String deckTitle) async {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    String code = 'SOLO${String.fromCharCodes(Iterable.generate(2, (_) => chars.codeUnitAt(Random().nextInt(chars.length))))}';
    
    await FirebaseFirestore.instance.collection('lobbies').doc(code).set({
      'hostId': user?.uid,
      'status': 'playing', 
      'players': [_userName],
      'deckId': deckId, 
      'deckTitle': '$deckTitle (Practice)',
      'questionDuration': 15, 
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (mounted) Navigator.push(context, MaterialPageRoute(builder: (context) => QuizScreen(lobbyCode: code)));
  }

  Future<void> _createLobby(String deckId, String deckTitle) async {
    var existingLobby = await FirebaseFirestore.instance
        .collection('lobbies')
        .where('hostId', isEqualTo: user?.uid)
        .where('deckId', isEqualTo: deckId)
        .where('status', isEqualTo: 'waiting')
        .get();

    if (existingLobby.docs.isNotEmpty) {
      String oldCode = existingLobby.docs.first.id;
      if (mounted) Navigator.push(context, MaterialPageRoute(builder: (context) => LobbyScreen(lobbyCode: oldCode, isHost: true)));
      return; 
    }

    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    String code = String.fromCharCodes(Iterable.generate(4, (_) => chars.codeUnitAt(Random().nextInt(chars.length))));
    
    await FirebaseFirestore.instance.collection('lobbies').doc(code).set({
      'hostId': user?.uid,
      'status': 'waiting',
      'players': [_userName],
      'deckId': deckId, 
      'deckTitle': deckTitle,
      'questionDuration': 15,
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (mounted) Navigator.push(context, MaterialPageRoute(builder: (context) => LobbyScreen(lobbyCode: code, isHost: true)));
  }

  Future<void> _joinLobby() async {
    String code = _joinCodeController.text.trim().toUpperCase();
    if (code.isEmpty) return;
    
    setState(() => _isJoining = true);

    try {
      var lobbyDoc = await FirebaseFirestore.instance.collection('lobbies').doc(code).get();

      if (!lobbyDoc.exists) {
        setState(() => _isJoining = false);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lobby not found! Check the code.'), backgroundColor: Colors.redAccent));
        return;
      }

      String deckTitle = lobbyDoc.data()?['deckTitle'] ?? 'Unknown Quiz';
      setState(() => _isJoining = false); 

      if (!mounted) return;
      bool confirmJoin = await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: accentColor.withOpacity(0.3))),
          title: const Text('Join Quiz?', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), 
          content: RichText(
            text: TextSpan(
              style: const TextStyle(color: Colors.white70, fontSize: 16),
              children: [
                const TextSpan(text: 'Are you sure you want to enter the room for:\n\n'),
                TextSpan(text: '"$deckTitle"', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 18)), 
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(backgroundColor: accentColor, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              child: const Text('Yes, Join', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ) ?? false;

      if (confirmJoin) {
        setState(() => _isJoining = true); 
        await FirebaseFirestore.instance.collection('lobbies').doc(code).update({
          'players': FieldValue.arrayUnion([_userName])
        });

        if (mounted) {
          _joinCodeController.clear();
          Navigator.push(context, MaterialPageRoute(builder: (context) => LobbyScreen(lobbyCode: code, isHost: false)));
        }
        setState(() => _isJoining = false);
      }
    } catch (e) {
      setState(() => _isJoining = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error joining room.'), backgroundColor: Colors.redAccent));
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor, 
      extendBody: true, 
      body: Stack(
        children: [
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 50.0, sigmaY: 50.0), 
              child: Container(
                color: Colors.black.withOpacity(0.1), 
              ),
            ),
          ),

          SafeArea(
            bottom: false, 
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                _buildHomeView(),    
                _buildLibraryView(), 
                _buildProfileView(), 
              ],
            ),
          ),

          Positioned(
            bottom: 30,
            left: MediaQuery.of(context).size.width * 0.15, 
            right: MediaQuery.of(context).size.width * 0.15,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(40),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                child: Container(
                  height: 70,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05), 
                    borderRadius: BorderRadius.circular(40),
                    border: Border.all(color: Colors.white.withOpacity(0.15), width: 1.5), 
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 20, spreadRadius: 5)
                    ]
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildNavItem(Icons.home_rounded, 0),
                      _buildNavItem(Icons.library_books_rounded, 1),
                      _buildNavItem(Icons.person_rounded, 2),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(IconData icon, int index) {
    bool isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedIndex = index),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 60,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              transform: Matrix4.translationValues(0, isSelected ? -5 : 0, 0), 
              child: Icon(
                icon,
                size: isSelected ? 32 : 26,
                color: isSelected ? accentColor : Colors.white38,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              width: isSelected ? 6 : 0,
              height: 6,
              decoration: BoxDecoration(
                color: accentColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: accentColor.withOpacity(0.8), blurRadius: 10, spreadRadius: 2) 
                ]
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildHomeView() {
    return RefreshIndicator(
      onRefresh: _handleRefresh,
      color: Colors.white,
      backgroundColor: accentColor,
      child: ListView(
        padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 120),
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_getGreeting(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white70, letterSpacing: 1.2)),
                    const SizedBox(height: 4),
                    Text(_userName, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: 16), 
              GestureDetector(
                onTap: () => setState(() => _selectedIndex = 2), 
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: accentColor.withOpacity(0.4), blurRadius: 15)],
                  ),
                  child: CircleAvatar(
                    radius: 28, backgroundColor: accentColor, foregroundColor: Colors.black,
                    child: Text(_userName.isNotEmpty ? _userName[0] : 'P', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 30),

          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cardColor, 
              borderRadius: BorderRadius.circular(25), 
              border: Border.all(color: Colors.white.withOpacity(0.1)), 
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 10))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8), 
                      decoration: BoxDecoration(color: accentColor.withOpacity(0.15), borderRadius: BorderRadius.circular(12)), 
                      child: Icon(Icons.flash_on_rounded, color: accentColor)
                    ),
                    const SizedBox(width: 12), 
                    const Text('Ready to Play?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)) 
                  ]
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _joinCodeController, 
                        textCapitalization: TextCapitalization.characters, 
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 3, color: Colors.white), 
                        decoration: InputDecoration(
                          hintText: 'ENTER CODE', 
                          hintStyle: const TextStyle(color: Colors.white38, letterSpacing: 2, fontSize: 16), 
                          filled: true, 
                          fillColor: inputFillColor, 
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none), 
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16)
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    _isJoining 
                      ? Padding(padding: const EdgeInsets.all(12.0), child: CircularProgressIndicator(color: accentColor)) 
                      : ElevatedButton(
                          onPressed: _joinLobby, 
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16), 
                            backgroundColor: accentColor, 
                            foregroundColor: Colors.black, 
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)), 
                            elevation: 8,
                            shadowColor: accentColor.withOpacity(0.5)
                          ), 
                          child: const Icon(Icons.arrow_forward_rounded, size: 26)
                        ),
                  ],
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 40),

          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('history').where('userId', isEqualTo: user?.uid).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return Center(child: CircularProgressIndicator(color: accentColor));
              
              var historyDocs = snapshot.data?.docs ?? [];
              
              int totalPlayed = historyDocs.length;
              int perfectScores = 0;
              double sumPercentage = 0;

              for (var doc in historyDocs) {
                var data = doc.data() as Map<String, dynamic>;
                int score = data['score'] ?? 0;
                int total = data['totalQuestions'] ?? 1;
                
                if (score == total && total > 0) perfectScores++;
                sumPercentage += (score / total);
              }
              
              int avgScore = totalPlayed > 0 ? ((sumPercentage / totalPlayed) * 100).round() : 0;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('LIFETIME STATS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white54, letterSpacing: 1.5)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _buildStatCard('Quizzes', '$totalPlayed', Icons.style, accentColor),
                      const SizedBox(width: 10),
                      _buildStatCard('Avg Score', '$avgScore%', Icons.analytics, const Color(0xFFD97706)), 
                      const SizedBox(width: 10),
                      _buildStatCard('Perfects', '$perfectScores', Icons.workspace_premium, const Color(0xFF059669)), 
                    ],
                  ),
                  
                  const SizedBox(height: 30),
                  const Text('RECENT SCORES', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white54, letterSpacing: 1.5)),
                  const SizedBox(height: 12),

                  if (historyDocs.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(40),
                      width: double.infinity,
                      decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withOpacity(0.08)), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 8)]),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.history_rounded, size: 50, color: Colors.white24),
                          SizedBox(height: 16),
                          Text("You haven't taken any quizzes yet.", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)), 
                        ],
                      ),
                    )
                  else ...[
                    Builder(
                      builder: (context) {
                        historyDocs.sort((a, b) {
                          var aTime = (a.data() as Map<String, dynamic>)['timestamp'] as Timestamp?;
                          var bTime = (b.data() as Map<String, dynamic>)['timestamp'] as Timestamp?;
                          if (aTime == null || bTime == null) return 0;
                          return bTime.compareTo(aTime); 
                        });

                        return ListView.builder(
                          shrinkWrap: true, 
                          physics: const NeverScrollableScrollPhysics(), 
                          itemCount: historyDocs.length,
                          itemBuilder: (context, index) {
                            var docId = historyDocs[index].id; 
                            var data = historyDocs[index].data() as Map<String, dynamic>;
                            int score = data['score'] ?? 0;
                            int total = data['totalQuestions'] ?? 1;
                            String title = data['deckTitle'] ?? 'Unknown Quiz';
                            DateTime? date = (data['timestamp'] as Timestamp?)?.toDate();
                            String dateString = date != null ? "${date.month}/${date.day}/${date.year}" : "Just now";
                            
                            bool passed = score >= (total / 2);
                            Color statusColor = passed ? Colors.greenAccent : Colors.redAccent;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: cardColor, 
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(color: Colors.white.withOpacity(0.08)),
                                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 5))],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(15),
                                child: Container(
                                  decoration: BoxDecoration(border: Border(left: BorderSide(color: statusColor, width: 6))),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.white)),
                                    subtitle: Text(dateString, style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w600)),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min, 
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          decoration: BoxDecoration(color: statusColor.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
                                          child: Text('$score / $total', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: statusColor)),
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.white38, size: 20),
                                          onPressed: () => _deleteHistoryRecord(docId),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      }
                    )
                  ]
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLibraryView() {
    return RefreshIndicator(
      onRefresh: _handleRefresh,
      color: Colors.white,
      backgroundColor: accentColor,
      child: ListView(
        padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 120),
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(child: Text('Your Quizzes', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis)),
              TextButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CreateDeckScreen(deckId: null))), 
                icon: Icon(Icons.add_circle, color: accentColor), 
                label: const Text('Create New', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white))
              )
            ],
          ),
          const SizedBox(height: 20),
          
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('decks').where('creatorId', isEqualTo: user?.uid).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return Center(child: Padding(padding: const EdgeInsets.all(20), child: CircularProgressIndicator(color: accentColor)));
              final decks = snapshot.data?.docs ?? [];
              if (decks.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40), 
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center, 
                      children: [
                        Icon(Icons.inventory_2_rounded, size: 60, color: Colors.white24), 
                        SizedBox(height: 16), 
                        Text("You haven't created any quizzes yet.", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w500))
                      ]
                    )
                  )
                );
              }
              return GridView.builder(
                shrinkWrap: true, 
                physics: const NeverScrollableScrollPhysics(), 
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 15, mainAxisSpacing: 15, childAspectRatio: 0.55),
                itemCount: decks.length,
                itemBuilder: (context, index) {
                  var deckData = decks[index].data() as Map<String, dynamic>;
                  int questionCount = (deckData['questions'] as List?)?.length ?? 0;
                  
                  return GestureDetector(
                    onTap: () => _createLobby(decks[index].id, deckData['title']),
                    child: Container(
                      decoration: BoxDecoration(
                        color: cardColor, 
                        borderRadius: BorderRadius.circular(20), 
                        border: Border.all(color: Colors.white.withOpacity(0.08)),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(12.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8), 
                                    decoration: BoxDecoration(color: inputFillColor, shape: BoxShape.circle), 
                                    child: Icon(Icons.school_rounded, color: accentColor)
                                  ),
                                  const SizedBox(height: 12),
                                  Expanded(
                                    child: Text(deckData['title'] ?? 'Untitled', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)), 
                                  ), 
                                  Text('$questionCount Questions', style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.05), 
                              borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(20), bottomRight: Radius.circular(20)),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                // FIX: Wrapped all action buttons in Expanded and removed hardcoded padding
                                Expanded(
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    tooltip: 'Practice Solo',
                                    icon: const Icon(Icons.play_arrow_rounded, color: Colors.greenAccent, size: 20),
                                    onPressed: () => _startSoloPractice(decks[index].id, deckData['title'] ?? 'Untitled'),
                                  ),
                                ),
                                Container(width: 1, height: 20, color: Colors.white12),
                                Expanded(
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    tooltip: 'Edit Quiz',
                                    icon: const Icon(Icons.edit_rounded, color: Colors.blueAccent, size: 18),
                                    onPressed: () {
                                      Navigator.push(
                                        context, 
                                        MaterialPageRoute(
                                          builder: (context) => CreateDeckScreen(deckId: decks[index].id)
                                        )
                                      );
                                    },
                                  ),
                                ),
                                Container(width: 1, height: 20, color: Colors.white12),
                                Expanded(
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    tooltip: 'View Results',
                                    icon: Icon(Icons.bar_chart_rounded, color: accentColor, size: 18),
                                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => HostDashboardScreen(deckId: decks[index].id, deckTitle: deckData['title'] ?? 'Untitled'))),
                                  ),
                                ),
                                Container(width: 1, height: 20, color: Colors.white12),
                                Expanded(
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    tooltip: 'Delete Quiz',
                                    icon: Colors.red[400] != null ? Icon(Icons.delete_outline_rounded, color: Colors.red[400], size: 18) : const Icon(Icons.delete_outline_rounded, size: 18),
                                    onPressed: () => _deleteDeck(decks[index].id, deckData['title'] ?? 'Untitled'),
                                  ),
                                ),
                              ],
                            ),
                          )
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProfileView() {
    return RefreshIndicator(
      onRefresh: _handleRefresh,
      color: Colors.white,
      backgroundColor: accentColor,
      child: ListView(
        padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 120),
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        children: [
          const Text('Profile', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 30),

          Column(
            children: [
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: accentColor.withOpacity(0.3), blurRadius: 20)],
                    ),
                    child: CircleAvatar(radius: 60, backgroundColor: accentColor, foregroundColor: Colors.black, child: Text(_userName.isNotEmpty ? _userName[0] : 'P', style: const TextStyle(fontSize: 50, fontWeight: FontWeight.w900))),
                  ),
                  GestureDetector(
                    onTap: _editDisplayName,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: const Color(0xFF1A1A1A), shape: BoxShape.circle, border: Border.all(color: accentColor, width: 2), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 8)]),
                      child: Icon(Icons.edit_rounded, color: accentColor, size: 20),
                    ),
                  )
                ],
              ),
              const SizedBox(height: 16),
              Text(_userName, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white), textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text(user?.email ?? 'Unknown Email', style: const TextStyle(fontSize: 14, color: Colors.white70, fontWeight: FontWeight.w500), textAlign: TextAlign.center),
            ],
          ),
          
          const SizedBox(height: 50),

          const Text('SETTINGS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white54, letterSpacing: 1.5)),
          const SizedBox(height: 12),
          
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.person_outline_rounded, color: accentColor),
                  title: const Text('Edit Display Name', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                  onTap: _editDisplayName,
                ),
                Divider(color: Colors.white.withOpacity(0.1), height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_outline_rounded, color: Colors.white70),
                  title: const Text('Change Password', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                  onTap: _changePassword,
                ),
              ],
            ),
          ),

          const SizedBox(height: 40),
          
          ElevatedButton.icon(
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Log Out', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: cardColor, 
              foregroundColor: Colors.redAccent, 
              elevation: 5,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15), 
                side: BorderSide(color: Colors.redAccent.withOpacity(0.5)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cardColor, 
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 5))],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)), 
            const SizedBox(height: 2),
            Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white54)),
          ],
        ),
      ),
    );
  }
}