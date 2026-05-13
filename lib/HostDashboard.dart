import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HostDashboardScreen extends StatefulWidget {
  final String deckId;
  final String deckTitle;

  const HostDashboardScreen({super.key, required this.deckId, required this.deckTitle});

  @override
  State<HostDashboardScreen> createState() => _HostDashboardScreenState();
}

class _HostDashboardScreenState extends State<HostDashboardScreen> {
  
  final Color backgroundColor = const Color.fromARGB(255, 8, 44, 27); // Pure Rich Black
  final Color accentColor = const Color(0xFFD4AF37); // Metallic Premium Gold
  final Color cardColor = const Color(0xFF1A1A1A); // Sleek Dark Charcoal
  final Color inputFillColor = const Color(0xFF262626); // Slightly lighter for inputs


  Future<void> _togglePauseGame() async {
    var lobbies = await FirebaseFirestore.instance.collection('lobbies')
        .where('deckId', isEqualTo: widget.deckId)
        .where('status', isEqualTo: 'playing') 
        .get();

    if (lobbies.docs.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No active game found to pause.', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), backgroundColor: Colors.redAccent));
      return;
    }

    var activeLobby = lobbies.docs.first;
    bool isCurrentlyPaused = activeLobby.data()['isPaused'] ?? false;

    await activeLobby.reference.update({
      'isPaused': !isCurrentlyPaused
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(!isCurrentlyPaused ? 'Game Paused ⏸️' : 'Game Resumed ▶️', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), 
          backgroundColor: !isCurrentlyPaused ? Colors.orange[700] : Colors.green[700]
        )
      );
    }
  }

  Future<void> _closeActiveRoom() async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: cardColor, // Dark Dialog
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: accentColor.withOpacity(0.3))),
        title: const Row(
          children: [
            Icon(Icons.stop_circle_rounded, color: Colors.redAccent, size: 28),
            SizedBox(width: 10),
            Text('Close Room?', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), // White Text
          ],
        ),
        content: const Text('This will permanently close the active lobby for this quiz. Students will no longer be able to join or submit answers.', style: TextStyle(color: Colors.white70)), // Light Text
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(color: Colors.white54))), 
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red[900], foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: const Text('Close Room', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      var lobbies = await FirebaseFirestore.instance.collection('lobbies').where('deckId', isEqualTo: widget.deckId).get();
      for (var doc in lobbies.docs) {
        await doc.reference.delete();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Room closed successfully!', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), backgroundColor: Colors.redAccent));
      }
    }
  }

  Future<void> _clearLeaderboard() async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: cardColor, // Dark Dialog
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: accentColor.withOpacity(0.3))),
        title: const Row(
          children: [
            Icon(Icons.delete_sweep_rounded, color: Colors.orangeAccent, size: 28),
            SizedBox(width: 10),
            Text('Clear Results?', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), // White Text
          ],
        ),
        content: const Text('Are you sure you want to wipe this leaderboard clean? This is useful if you want to give the same quiz to a new class. (Students will still keep their scores on their profiles!).', style: TextStyle(color: Colors.white70)), 
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(color: Colors.white54))), 
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange[800], foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: const Text('Clear Data', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      var history = await FirebaseFirestore.instance.collection('history').where('deckId', isEqualTo: widget.deckId).get();
      for (var doc in history.docs) {
        // --- FIX: We merely hide it from the host, keeping the student's copy safe! ---
        await doc.reference.update({'clearedByHost': true});
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text('Leaderboard cleared! Ready for a new class.', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black)), backgroundColor: accentColor));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor, // --- Pure Black Background ---
      appBar: AppBar(
        title: const Text('Quiz Analytics', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white)), 
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: accentColor), // Gold Back Arrow
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: accentColor), // Gold Menu Icon
            color: cardColor, // Dark Popup Background
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide(color: accentColor.withOpacity(0.3))),
            onSelected: (value) {
              if (value == 'pause_game') _togglePauseGame();
              if (value == 'close_room') _closeActiveRoom();
              if (value == 'clear_board') _clearLeaderboard();
            },
            itemBuilder: (BuildContext context) => [
              PopupMenuItem(
                value: 'pause_game',
                child: Row(
                  children: [
                    Icon(Icons.pause_circle_filled_rounded, color: accentColor), // Gold Icon
                    const SizedBox(width: 10),
                    const Text('Pause / Resume Game', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuDivider(height: 1),
              const PopupMenuItem(
                value: 'close_room',
                child: Row(
                  children: [
                    Icon(Icons.stop_circle_outlined, color: Colors.redAccent),
                    SizedBox(width: 10),
                    Text('Stop / Close Room', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.redAccent)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'clear_board',
                child: Row(
                  children: [
                    Icon(Icons.delete_sweep_rounded, color: Colors.orangeAccent),
                    SizedBox(width: 10),
                    Text('Reset Leaderboard', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orangeAccent)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('history').where('deckId', isEqualTo: widget.deckId).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: accentColor));
          }

          if (!snapshot.hasData) return const SizedBox();

          // --- FIX: Filter out any records the host has soft-deleted ---
          var results = snapshot.data!.docs.where((doc) {
            var data = doc.data() as Map<String, dynamic>;
            return data['clearedByHost'] != true;
          }).toList();

          if (results.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.analytics_outlined, size: 80, color: Colors.white24),
                  SizedBox(height: 16),
                  Text('No one has taken this quiz yet.', style: TextStyle(color: Colors.white70, fontSize: 18, fontWeight: FontWeight.bold)),
                  SizedBox(height: 8),
                  Text('Share the room code to get started!', style: TextStyle(color: Colors.white54, fontSize: 14)),
                ],
              ),
            );
          }
          
          results.sort((a, b) {
            int scoreA = (a.data() as Map<String, dynamic>)['score'] ?? 0;
            int scoreB = (b.data() as Map<String, dynamic>)['score'] ?? 0;
            return scoreB.compareTo(scoreA); 
          });

          int totalPlayers = results.length;
          int totalQuestions = (results[0].data() as Map<String, dynamic>)['totalQuestions'] ?? 1;
          double totalScoreSum = 0;
          for (var doc in results) {
            totalScoreSum += (doc.data() as Map<String, dynamic>)['score'] ?? 0;
          }
          double averageScore = totalScoreSum / totalPlayers;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // --- PREMIUM HEADER CARD WITH STATS (DARK CHARCOAL) ---
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: cardColor, // Dark Card
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(color: accentColor.withOpacity(0.3)), // Subtle Gold Border
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 15, offset: const Offset(0, 8))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('LEADERBOARD FOR', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5)), 
                    const SizedBox(height: 5),
                    Text(widget.deckTitle, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900), maxLines: 2, overflow: TextOverflow.ellipsis), // White Text
                    const SizedBox(height: 24),
                    
                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(color: inputFillColor, borderRadius: BorderRadius.circular(15)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildStatColumn('Players', '$totalPlayers'),
                          Container(width: 1, height: 30, color: Colors.white12),
                          _buildStatColumn('Average', '${averageScore.toStringAsFixed(1)} / $totalQuestions'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.0),
                child: Text('STUDENT RANKINGS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white54, letterSpacing: 1.5)), 
              ),
              const SizedBox(height: 10),

              // --- THE LEADERBOARD LIST (DARK CARDS) ---
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  physics: const BouncingScrollPhysics(),
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    var data = results[index].data() as Map<String, dynamic>;
                    
                    String studentName = data['playerName'] ?? 'Unknown Player';
                    int score = data['score'] ?? 0;
                    int total = data['totalQuestions'] ?? 1;
                    
                    DateTime? date = (data['timestamp'] as Timestamp?)?.toDate();
                    String timeString = date != null ? "${date.month}/${date.day} at ${date.hour > 12 ? date.hour - 12 : date.hour}:${date.minute.toString().padLeft(2, '0')} ${date.hour >= 12 ? 'PM' : 'AM'}" : "Just now";

                    bool passed = score >= (total / 2);

                    // --- Medal Colors for 1st, 2nd, 3rd ---
                    Color medalColor = inputFillColor;
                    Color rankTextColor = Colors.white;
                    if (index == 0) { medalColor = accentColor; rankTextColor = Colors.black; } // Gold
                    else if (index == 1) { medalColor = Colors.grey.shade400; rankTextColor = Colors.black; } // Silver
                    else if (index == 2) { medalColor = Colors.brown.shade300; rankTextColor = Colors.white; } // Bronze

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: cardColor, // Dark List Cards
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: index == 0 ? accentColor.withOpacity(0.5) : Colors.white12), // Highlight 1st place with gold border
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))],
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        leading: CircleAvatar(
                          backgroundColor: medalColor,
                          child: Text('${index + 1}', style: TextStyle(color: rankTextColor, fontWeight: FontWeight.bold, fontSize: 18)),
                        ),
                        title: Text(studentName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white)), // White Text
                        subtitle: Text(timeString, style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w500)), 
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: passed ? Colors.greenAccent.withOpacity(0.1) : Colors.redAccent.withOpacity(0.1), 
                            borderRadius: BorderRadius.circular(15)
                          ),
                          child: Text(
                            '$score / $total', 
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: passed ? Colors.greenAccent : Colors.redAccent),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatColumn(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
      ],
    );
  }
}