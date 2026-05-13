import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// Define the available question types
enum QuestionType { multipleChoice, trueFalse, identification }

class CreateDeckScreen extends StatefulWidget {
  final String? deckId; // Optional ID for Edit Mode

  const CreateDeckScreen({super.key, this.deckId});

  @override
  State<CreateDeckScreen> createState() => _CreateDeckScreenState();
}

class _CreateDeckScreenState extends State<CreateDeckScreen> {
  final _titleController = TextEditingController();
  final _qController = TextEditingController();
  
  // Multiple Choice Controllers
  final _choice1Controller = TextEditingController();
  final _choice2Controller = TextEditingController();
  final _choice3Controller = TextEditingController();
  final _choice4Controller = TextEditingController();
  
  // Identification Controller
  final _identificationController = TextEditingController();
  
  QuestionType _selectedType = QuestionType.multipleChoice;
  int _correctChoiceIndex = 0; // Used for both MCQ (0-3) and T/F (0 for True, 1 for False)
  
  final List<Map<String, dynamic>> _questions = [];
  bool _isSaving = false;
  bool _isLoadingDeck = false;

  // --- Premium Luxury Palette ---
  final Color backgroundColor = const Color.fromARGB(255, 8, 44, 27);
  final Color accentColor = const Color(0xFFD4AF37);
  final Color cardColor = const Color(0xFF1A1A1A);
  final Color inputFillColor = const Color(0xFF262626);

  @override
  void initState() {
    super.initState();
    // If a deckId was passed, we are in Edit Mode. Load the existing data.
    if (widget.deckId != null) {
      _loadExistingDeck();
    }
  }

  Future<void> _loadExistingDeck() async {
    setState(() => _isLoadingDeck = true);
    try {
      var doc = await FirebaseFirestore.instance.collection('decks').doc(widget.deckId).get();
      if (doc.exists) {
        var data = doc.data()!;
        setState(() {
          _titleController.text = data['title'] ?? '';
          if (data['questions'] != null) {
            _questions.addAll(List<Map<String, dynamic>>.from(data['questions']));
          }
        });
      }
    } catch (e) {
      _showError('Failed to load existing quiz');
    }
    setState(() => _isLoadingDeck = false);
  }

  // CRITICAL: Always dispose controllers to prevent memory leaks
  @override
  void dispose() {
    _titleController.dispose();
    _qController.dispose();
    _choice1Controller.dispose();
    _choice2Controller.dispose();
    _choice3Controller.dispose();
    _choice4Controller.dispose();
    _identificationController.dispose();
    super.dispose();
  }

  void _addQuestion() {
    bool isValid = false;
    Map<String, dynamic> newQuestion = {};

    if (_qController.text.trim().isEmpty) {
      _showError('Please enter a question!');
      return;
    }

    // Handle different question types
    switch (_selectedType) {
      case QuestionType.multipleChoice:
        if (_choice1Controller.text.isNotEmpty &&
            _choice2Controller.text.isNotEmpty &&
            _choice3Controller.text.isNotEmpty &&
            _choice4Controller.text.isNotEmpty) {
          isValid = true;
          newQuestion = {
            'type': 'multiple_choice',
            'question': _qController.text.trim(),
            'choices': [
              _choice1Controller.text.trim(),
              _choice2Controller.text.trim(),
              _choice3Controller.text.trim(),
              _choice4Controller.text.trim(),
            ],
            'correctIndex': _correctChoiceIndex,
          };
        }
        break;
      case QuestionType.trueFalse:
        isValid = true;
        newQuestion = {
          'type': 'true_false',
          'question': _qController.text.trim(),
          'isTrue': _correctChoiceIndex == 0, // 0 is True, 1 is False
        };
        break;
      case QuestionType.identification:
        if (_identificationController.text.trim().isNotEmpty) {
          isValid = true;
          newQuestion = {
            'type': 'identification',
            'question': _qController.text.trim(),
            'answer': _identificationController.text.trim(),
          };
        }
        break;
    }

    if (isValid) {
      setState(() {
        _questions.add(newQuestion);
        
        // Clear fields
        _qController.clear();
        _choice1Controller.clear();
        _choice2Controller.clear();
        _choice3Controller.clear();
        _choice4Controller.clear();
        _identificationController.clear();
        _correctChoiceIndex = 0;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✨ Question added successfully!', style: TextStyle(fontWeight: FontWeight.bold)), 
          backgroundColor: Colors.green, 
          duration: Duration(seconds: 1)
        ),
      );
    } else {
      _showError('Please fill out all required fields!');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message, style: const TextStyle(fontWeight: FontWeight.bold)), backgroundColor: Colors.redAccent),
    );
  }

  // --- BULK IMPORT FROM EXCEL ---
  void _openBulkImport() {
    final importController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true, 
        backgroundColor: cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: accentColor.withOpacity(0.3))),
        title: Row(
          children: [
            Icon(Icons.table_chart_rounded, color: accentColor),
            const SizedBox(width: 10),
            const Text('Bulk Import', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Currently supports Multiple Choice.\nColumns: Q | OptA | OptB | OptC | OptD | Answer (0-3)',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: importController,
              maxLines: 6,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Paste from spreadsheet here...',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: inputFillColor,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () {
              int addedCount = 0;
              List<String> lines = importController.text.split('\n');
              
              for (var line in lines) {
                if (line.trim().isEmpty) continue;
                List<String> parts = line.split('\t');
                if (parts.length != 6) parts = line.split('|'); 
                
                if (parts.length == 6) {
                  setState(() {
                    _questions.add({
                      'type': 'multiple_choice', // Tag imported items as multiple choice
                      'question': parts[0].trim(),
                      'choices': [parts[1].trim(), parts[2].trim(), parts[3].trim(), parts[4].trim()],
                      'correctIndex': int.tryParse(parts[5].trim()) ?? 0,
                    });
                  });
                  addedCount++;
                }
              }
              
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('✅ $addedCount questions imported!'), backgroundColor: Colors.green),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: accentColor, foregroundColor: Colors.black),
            child: const Text('Import', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _saveQuiz() async {
    if (_titleController.text.isEmpty || _questions.isEmpty) {
      _showError('Add a title and at least 1 question!');
      return;
    }
    setState(() => _isSaving = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      
      if (widget.deckId == null) {
        // CREATE NEW DECK
        await FirebaseFirestore.instance.collection('decks').add({
          'title': _titleController.text.trim(),
          'creatorId': user?.uid,
          'questions': _questions,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        // UPDATE EXISTING DECK
        await FirebaseFirestore.instance.collection('decks').doc(widget.deckId).update({
          'title': _titleController.text.trim(),
          'questions': _questions,
        });
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _isSaving = false);
      _showError('Error saving quiz: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingDeck) {
      return Scaffold(
        backgroundColor: backgroundColor,
        body: Center(child: CircularProgressIndicator(color: accentColor)),
      );
    }

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(widget.deckId == null ? 'Quiz Builder' : 'Edit Quiz', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.5)), 
        centerTitle: true,
        backgroundColor: Colors.transparent, 
        elevation: 0,
        iconTheme: IconThemeData(color: accentColor),
      ),
      body: SafeArea(
        child: SingleChildScrollView( 
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // --- TITLE CARD ---
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accentColor.withOpacity(0.2)),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 10, offset: const Offset(0, 5))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('QUIZ TITLE', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white54, letterSpacing: 1.5)), 
                    const SizedBox(height: 8),
                    TextField(
                      controller: _titleController,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Subject, Section!',
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 24), 
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                        filled: true, 
                        fillColor: inputFillColor,
                        contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 30),
              
              // --- DRAFT QUESTION CARD ---
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(25), 
                  border: Border.all(color: accentColor.withOpacity(0.2)),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 20, offset: const Offset(0, 10))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(color: accentColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                                child: Icon(Icons.edit_note, color: accentColor),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'Draft Question', 
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _openBulkImport, 
                          icon: Icon(Icons.table_chart_rounded, color: accentColor, size: 18),
                          label: Text('Paste Excel', style: TextStyle(color: accentColor, fontWeight: FontWeight.bold, fontSize: 12)),
                        )
                      ],
                    ),
                    const SizedBox(height: 20),
                    
                    // --- QUESTION TYPE SELECTOR ---
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildTypeSelector(QuestionType.multipleChoice, 'Multiple Choice', Icons.list),
                          const SizedBox(width: 10),
                          _buildTypeSelector(QuestionType.trueFalse, 'True/False', Icons.rule),
                          const SizedBox(width: 10),
                          _buildTypeSelector(QuestionType.identification, 'Identification', Icons.short_text),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                    
                    // QUESTION INPUT
                    TextField(
                      controller: _qController, 
                      maxLines: 3,
                      minLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white), 
                      decoration: InputDecoration(
                        hintText: 'Type your question here...',
                        hintStyle: const TextStyle(color: Colors.white38),
                        filled: true,
                        fillColor: inputFillColor, 
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                      )
                    ),
                    
                    const SizedBox(height: 24),
                    const Text('ANSWER', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1)), 
                    const SizedBox(height: 12),
                    
                    // --- DYNAMIC INPUT FIELDS BASED ON TYPE ---
                    if (_selectedType == QuestionType.multipleChoice) ...[
                      _buildChoiceRow(0, _choice1Controller, 'Option A'),
                      _buildChoiceRow(1, _choice2Controller, 'Option B'),
                      _buildChoiceRow(2, _choice3Controller, 'Option C'),
                      _buildChoiceRow(3, _choice4Controller, 'Option D'),
                    ] else if (_selectedType == QuestionType.trueFalse) ...[
                      _buildTrueFalseRow(0, 'True'),
                      _buildTrueFalseRow(1, 'False'),
                    ] else if (_selectedType == QuestionType.identification) ...[
                      TextField(
                        controller: _identificationController,
                        style: const TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold),
                        decoration: InputDecoration(
                          hintText: 'Enter the exact correct answer...',
                          hintStyle: const TextStyle(color: Colors.white38, fontWeight: FontWeight.normal),
                          filled: true,
                          fillColor: inputFillColor,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide(color: accentColor.withOpacity(0.5), width: 1),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide(color: accentColor, width: 2),
                          ),
                        ),
                      ),
                    ],
                    
                    const SizedBox(height: 24),
                    
                    ElevatedButton.icon(
                      onPressed: _addQuestion,
                      icon: const Icon(Icons.add),
                      label: const Text('Add to Quiz', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: accentColor,
                        foregroundColor: Colors.black,
                        elevation: 5,
                        shadowColor: accentColor.withOpacity(0.4),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 30),
              
              // --- LIST OF ADDED QUESTIONS ---
              if (_questions.isNotEmpty) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('YOUR QUESTIONS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white54, letterSpacing: 1.5)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: inputFillColor, borderRadius: BorderRadius.circular(10)), 
                      child: Text('${_questions.length}', style: TextStyle(color: accentColor, fontWeight: FontWeight.bold)),
                    )
                  ],
                ),
                const SizedBox(height: 10),
                
                ListView.builder(
                  shrinkWrap: true, 
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _questions.length,
                  itemBuilder: (context, index) {
                    final q = _questions[index];
                    String typeLabel = '';
                    String answerDisplay = '';

                    // Determine how to display the correct answer based on type
                    if (q['type'] == 'multiple_choice') {
                      typeLabel = 'MCQ';
                      answerDisplay = q['choices'][q['correctIndex']];
                    } else if (q['type'] == 'true_false') {
                      typeLabel = 'T/F';
                      answerDisplay = q['isTrue'] ? 'True' : 'False';
                    } else if (q['type'] == 'identification') {
                      typeLabel = 'Ident.';
                      answerDisplay = q['answer'];
                    }

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 5,
                      shadowColor: Colors.black.withOpacity(0.5),
                      color: cardColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                        side: BorderSide(color: accentColor.withOpacity(0.1)),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        leading: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 14,
                              backgroundColor: accentColor.withOpacity(0.1), 
                              foregroundColor: accentColor, 
                              child: Text('${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))
                            ),
                            const SizedBox(height: 4),
                            Text(typeLabel, style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        title: Text(q['question'], maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)), 
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6.0),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle, color: Colors.greenAccent, size: 16),
                              const SizedBox(width: 6),
                              Expanded(child: Text(answerDisplay, style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.w600))),
                            ],
                          ),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                          onPressed: () => setState(() => _questions.removeAt(index)),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),
              ],
              
              // --- PUBLISH / UPDATE BUTTON ---
              _isSaving 
                ? Center(child: CircularProgressIndicator(color: accentColor))
                : ElevatedButton.icon(
                    onPressed: _saveQuiz,
                    icon: Icon(widget.deckId == null ? Icons.cloud_upload : Icons.update),
                    label: Text(widget.deckId == null ? 'Publish Quiz' : 'Update Quiz', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      backgroundColor: accentColor,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      elevation: 8,
                      shadowColor: accentColor.withOpacity(0.4),
                    ),
                  ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  // Helper widget to select the Question Type
  Widget _buildTypeSelector(QuestionType type, String label, IconData icon) {
    bool isSelected = _selectedType == type;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedType = type;
          _correctChoiceIndex = 0; // Reset index when switching types
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withOpacity(0.2) : inputFillColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? accentColor : Colors.transparent),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: isSelected ? accentColor : Colors.white54),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? accentColor : Colors.white54,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Builder for Multiple Choice inputs
  Widget _buildChoiceRow(int index, TextEditingController controller, String label) {
    bool isSelected = _correctChoiceIndex == index;

    return GestureDetector(
      onTap: () => setState(() => _correctChoiceIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withOpacity(0.1) : inputFillColor,
          border: Border.all(color: isSelected ? accentColor : Colors.white12, width: isSelected ? 2 : 1),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            Radio<int>(
              value: index,
              groupValue: _correctChoiceIndex,
              activeColor: accentColor,
              fillColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
                if (states.contains(WidgetState.selected)) return accentColor;
                return Colors.white54;
              }),
              onChanged: (value) {
                if (value != null) setState(() => _correctChoiceIndex = value);
              },
            ),
            Expanded(
              child: TextField(
                controller: controller, 
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: Colors.white),
                decoration: InputDecoration(
                  hintText: label,
                  hintStyle: const TextStyle(color: Colors.white38),
                  border: InputBorder.none, 
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Builder for True/False inputs
  Widget _buildTrueFalseRow(int index, String label) {
    bool isSelected = _correctChoiceIndex == index;

    return GestureDetector(
      onTap: () => setState(() => _correctChoiceIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withOpacity(0.1) : inputFillColor,
          border: Border.all(color: isSelected ? accentColor : Colors.white12, width: isSelected ? 2 : 1),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            Radio<int>(
              value: index,
              groupValue: _correctChoiceIndex,
              activeColor: accentColor,
              fillColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
                if (states.contains(WidgetState.selected)) return accentColor;
                return Colors.white54;
              }),
              onChanged: (value) {
                if (value != null) setState(() => _correctChoiceIndex = value);
              },
            ),
            Text(
              label,
              style: TextStyle(fontSize: 16, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}