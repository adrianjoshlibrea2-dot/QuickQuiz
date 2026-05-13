import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; 
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'QuizScreen.dart';
import 'HostScreen.dart'; 

class LobbyScreen extends StatefulWidget {
  final String lobbyCode;
  final bool isHost;

  const LobbyScreen({super.key, required this.lobbyCode, required this.isHost});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  // --- Track Active Tab (0 = Players, 1 = Chat) ---
  int _currentTab = 0; 

  // --- NEW: Premium Luxury Palette (Dark Mode) ---
  final Color backgroundColor = const Color.fromARGB(255, 8, 44, 27); // Pure Rich Black
  final Color accentColor = const Color(0xFFD4AF37); // Metallic Premium Gold
  final Color cardColor = const Color(0xFF1A1A1A); // Sleek Dark Charcoal
  final Color inputFillColor = const Color(0xFF262626); // Slightly lighter for inputs

  Future<void> _startQuiz() async {
    await FirebaseFirestore.instance.collection('lobbies').doc(widget.lobbyCode).update({
      'status': 'playing'
    });
  }

  void _copyCodeToClipboard(BuildContext context) {
    Clipboard.setData(ClipboardData(text: widget.lobbyCode));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white),
            SizedBox(width: 10),
            Text('Room code copied!', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          ],
        ),
        backgroundColor: Colors.green[700],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    String currentUserName = 'PLAYER';
    if (user?.displayName != null && user!.displayName!.isNotEmpty) {
      currentUserName = user.displayName!.toUpperCase();
    } else {
      currentUserName = user?.email?.split('@').first.toUpperCase() ?? 'PLAYER';
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('lobbies').doc(widget.lobbyCode).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return Scaffold(backgroundColor: backgroundColor, body: Center(child: CircularProgressIndicator(color: accentColor)));

        var lobbyData = snapshot.data!.data() as Map<String, dynamic>?;
        if (lobbyData == null) {
          return Scaffold(
            backgroundColor: backgroundColor, 
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.link_off_rounded, size: 80, color: Colors.white24),
                  const SizedBox(height: 16),
                  const Text('Lobby closed by host.', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(backgroundColor: accentColor, foregroundColor: Colors.black),
                    child: const Text('Go Back', style: TextStyle(fontWeight: FontWeight.bold)),
                  )
                ],
              ),
            ),
          );
        }

        if (lobbyData['status'] == 'playing') {
          if (widget.isHost) {
            return HostLiveScreen(lobbyCode: widget.lobbyCode); 
          } else {
            return QuizScreen(lobbyCode: widget.lobbyCode); 
          }
        }

        List<dynamic> players = lobbyData['players'] ?? [];
        String hostName = players.isNotEmpty ? players[0] : 'Unknown';
        String quizTitle = lobbyData['deckTitle'] ?? 'Loading Quiz...';
        int currentDuration = lobbyData['questionDuration'] ?? 15;

        return Scaffold(
          backgroundColor: backgroundColor, // --- Dark Background ---
          resizeToAvoidBottomInset: true, 
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            iconTheme: IconThemeData(color: accentColor), // Gold Icon
            centerTitle: true,
            title: const Text('WAITING ROOM', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 2)),
            leading: IconButton(
              icon: const Icon(Icons.close_rounded, size: 28),
              tooltip: 'Leave Room',
              onPressed: () => showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  backgroundColor: cardColor, // Dark Dialog
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: accentColor.withOpacity(0.3))),
                  title: const Text('Leave Room?', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                  content: Text(
                    widget.isHost ? 'Are you sure? This will not close the room, but you will leave the lobby.' : 'Are you sure you want to leave this quiz?', 
                    style: const TextStyle(color: Colors.white70)
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context); 
                        Navigator.pop(context); 
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red[900], foregroundColor: Colors.white),
                      child: const Text('Leave'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // --- 1. COMPACT HEADER TICKET ---
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardColor, // Dark Charcoal
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: accentColor.withOpacity(0.2)), // Subtle Gold Border
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 10, offset: const Offset(0, 5))],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(color: inputFillColor, borderRadius: BorderRadius.circular(10)),
                                child: Text('Hosted by: $hostName', style: TextStyle(fontWeight: FontWeight.bold, color: accentColor, fontSize: 12)),
                              ),
                              const SizedBox(height: 8),
                              Text(quizTitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white), maxLines: 2, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                        Container(width: 2, height: 60, color: Colors.white12, margin: const EdgeInsets.symmetric(horizontal: 16)),
                        GestureDetector(
                          onTap: () => _copyCodeToClipboard(context),
                          child: Column(
                            children: [
                              const Text('JOIN CODE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white54, letterSpacing: 1)),
                              const SizedBox(height: 4),
                              Text(widget.lobbyCode, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: accentColor)), // Gold Code
                              const SizedBox(height: 4),
                              const Icon(Icons.copy_rounded, color: Colors.white38, size: 16),
                            ],
                          ),
                        )
                      ],
                    ),
                  ),
                ),
                
                const SizedBox(height: 20),

                // --- 2. CUSTOM TAB SWITCHER ---
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Container(
                    decoration: BoxDecoration(color: Colors.black.withOpacity(0.4), borderRadius: BorderRadius.circular(15)),
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        _buildTabButton(0, 'Players (${players.length})', Icons.people_alt_rounded),
                        _buildTabButton(1, 'Lobby Chat', Icons.chat_bubble_rounded),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // --- 3. UNIFIED BOTTOM SHEET ---
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: cardColor, // Dark Charcoal background for the lists
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
                      border: Border(top: BorderSide(color: accentColor.withOpacity(0.1))), // Faint top glow
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 20, offset: const Offset(0, -5))],
                    ),
                    child: Column(
                      children: [
                        
                        // --- DYNAMIC CONTENT (PLAYERS OR CHAT) ---
                        Expanded(
                          child: IndexedStack(
                            index: _currentTab,
                            children: [
                              // TAB 0: PLAYERS GRID
                              _buildPlayersGrid(players, hostName),
                              
                              // TAB 1: CHAT BOX
                              _LobbyChatBox(
                                lobbyCode: widget.lobbyCode,
                                userName: currentUserName,
                                isHost: widget.isHost,
                                accentColor: accentColor,
                                cardColor: cardColor,
                                inputFillColor: inputFillColor,
                              ),
                            ],
                          ),
                        ),

                        // Divider before controls
                        Container(height: 1, color: Colors.white12),

                        // --- 4. BOTTOM CONTROLS ---
                        Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: widget.isHost 
                            ? _buildHostControls(currentDuration) 
                            : _buildGuestWaiting(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- HELPER WIDGETS ---

  Widget _buildTabButton(int index, String title, IconData icon) {
    bool isActive = _currentTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _currentTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isActive ? accentColor : Colors.transparent, // Gold when active
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: isActive ? Colors.black : Colors.white54),
              const SizedBox(width: 8),
              Text(
                title, 
                style: TextStyle(
                  fontWeight: FontWeight.bold, 
                  color: isActive ? Colors.black : Colors.white54
                )
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlayersGrid(List<dynamic> players, String hostName) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        alignment: WrapAlignment.center,
        children: players.map((player) {
          bool isThisHost = player == hostName;
          return Chip(
            avatar: CircleAvatar(
              backgroundColor: isThisHost ? backgroundColor : Colors.white24,
              child: Icon(isThisHost ? Icons.workspace_premium_rounded : Icons.person_rounded, size: 14, color: isThisHost ? accentColor : Colors.white),
            ),
            label: Text(player, style: TextStyle(fontWeight: FontWeight.bold, color: isThisHost ? Colors.black : Colors.white, fontSize: 13)),
            backgroundColor: isThisHost ? accentColor : inputFillColor,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide.none),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildHostControls(int currentDuration) {
    return Row(
      children: [
        // Compact Timer Dropdown
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: inputFillColor, borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.white12)),
          child: Row(
            children: [
              const Icon(Icons.timer_outlined, color: Colors.white54, size: 20),
              const SizedBox(width: 5),
              DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: currentDuration,
                  dropdownColor: cardColor, 
                  icon: const Icon(Icons.arrow_drop_down, color: Colors.white),
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16),
                  items: [10, 15, 20, 25, 30, 45, 60].map((int value) {
                    return DropdownMenuItem<int>(value: value, child: Text('${value}s'));
                  }).toList(),
                  onChanged: (int? newValue) async {
                    if (newValue != null) {
                      await FirebaseFirestore.instance.collection('lobbies').doc(widget.lobbyCode).update({'questionDuration': newValue});
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        // Expanded Start Button
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _startQuiz,
            icon: const Icon(Icons.play_arrow_rounded, size: 24), 
            label: const Text('START GAME', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1)), 
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: Colors.green[700], // Kept Green for the "Go" action, but you can change to accentColor if preferred!
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              elevation: 5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGuestWaiting() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 3, color: accentColor)), // Gold Spinner
          const SizedBox(width: 16),
          const Text('Waiting for host to start...', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)), 
        ],
      ),
    );
  }
}


// ============================================================================
// --- COMPACT LOBBY CHAT WIDGET WITH EDIT/DELETE ---
// ============================================================================
class _LobbyChatBox extends StatefulWidget {
  final String lobbyCode;
  final String userName;
  final bool isHost;
  final Color accentColor;
  final Color cardColor;
  final Color inputFillColor;

  const _LobbyChatBox({
    required this.lobbyCode,
    required this.userName,
    required this.isHost,
    required this.accentColor,
    required this.cardColor,
    required this.inputFillColor,
  });

  @override
  State<_LobbyChatBox> createState() => _LobbyChatBoxState();
}

class _LobbyChatBoxState extends State<_LobbyChatBox> {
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

  // --- EDIT MESSAGE LOGIC ---
  Future<void> _editMessage(String docId, String currentText) async {
    final editController = TextEditingController(text: currentText);
    
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: widget.cardColor, // Dark Dialog
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: widget.accentColor.withOpacity(0.3))),
        title: const Text('Edit Message', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        content: TextField(
          controller: editController,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            filled: true,
            fillColor: widget.inputFillColor,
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
            style: ElevatedButton.styleFrom(backgroundColor: widget.accentColor, foregroundColor: Colors.black),
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  // --- DELETE MESSAGE LOGIC ---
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
        // Messages Area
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
                return const Center(child: CircularProgressIndicator(color: Colors.white24));
              }
              
              final messages = snapshot.data?.docs ?? [];
              
              if (messages.isEmpty) {
                return const Center(
                  child: Text('Say hi to the class! 👋\n(Long-press your messages to edit)', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontStyle: FontStyle.italic)),
                );
              }

              return ListView.builder(
                reverse: true, // Auto-scrolls to bottom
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
                      // --- LONG PRESS TO EDIT/DELETE ---
                      onLongPress: isMe ? () {
                        showModalBottomSheet(
                          context: context,
                          backgroundColor: widget.cardColor,
                          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                          builder: (context) => SafeArea(
                            child: Wrap(
                              children: [
                                ListTile(
                                  leading: const Icon(Icons.edit_rounded, color: Colors.blueAccent),
                                  title: const Text('Edit Message', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                  onTap: () {
                                    Navigator.pop(context);
                                    _editMessage(docId, msg['text']);
                                  },
                                ),
                                ListTile(
                                  leading: const Icon(Icons.delete_rounded, color: Colors.redAccent),
                                  title: const Text('Delete Message', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
                          color: isMe ? widget.accentColor : widget.inputFillColor,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(15),
                            topRight: const Radius.circular(15),
                            bottomLeft: isMe ? const Radius.circular(15) : const Radius.circular(0),
                            bottomRight: isMe ? const Radius.circular(0) : const Radius.circular(15),
                          ),
                          border: isMe ? null : Border.all(color: senderIsHost ? widget.accentColor : Colors.white12, width: senderIsHost ? 1 : 1),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 5, offset: const Offset(0, 2))],
                        ),
                        child: Column(
                          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: [
                            if (!isMe)
                              Text(
                                senderIsHost ? '${msg['sender']} (Host)' : msg['sender'], 
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: senderIsHost ? widget.accentColor : Colors.white54)
                              ),
                            if (!isMe) const SizedBox(height: 4),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Flexible(
                                  child: Text(
                                    msg['text'], 
                                    style: TextStyle(fontSize: 15, color: isMe ? Colors.black : Colors.white, fontWeight: FontWeight.w500)
                                  ),
                                ),
                                if (isEdited) ...[
                                  const SizedBox(width: 6),
                                  Text('(edited)', style: TextStyle(fontSize: 10, color: isMe ? Colors.black54 : Colors.white38, fontStyle: FontStyle.italic)),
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
        
        // Input Area
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          color: Colors.transparent,
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(color: Colors.white, fontSize: 15), 
                  decoration: InputDecoration(
                    hintText: 'Type a message...',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 15),
                    filled: true,
                    fillColor: widget.inputFillColor,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(25), borderSide: BorderSide.none),
                  ),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                decoration: BoxDecoration(color: widget.accentColor, shape: BoxShape.circle),
                child: IconButton(
                  icon: const Icon(Icons.send_rounded, color: Colors.black, size: 20),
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