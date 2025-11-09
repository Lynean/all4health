import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:all4health/models/mood_entry.dart';
import 'package:all4health/services/mood_service.dart';

class CheckInSheet extends StatefulWidget {
  const CheckInSheet({super.key});

  @override
  State<CheckInSheet> createState() => _CheckInSheetState();
}

class _CheckInSheetState extends State<CheckInSheet> {
  final _moodService = MoodService();

  final TextEditingController _notesCtrl = TextEditingController();
  final List<String> _triggers = [
    'Work', 'Sleep', 'Exercise', 'Social', 'Weather',
    'Health', 'Diet', 'Family', 'Travel', 'Caffeine',
  ];
  final Set<String> _selectedTriggers = {};

  String? _selectedMood; // great, good, okay, low, bad
  bool _saving = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<String> _ensureUserId() async {
    final auth = fb_auth.FirebaseAuth.instance;
    if (auth.currentUser == null) {
      final cred = await auth.signInAnonymously();
      return cred.user!.uid;
    }
    return auth.currentUser!.uid;
  }

  Future<void> _save() async {
    if (_selectedMood == null) return;
    setState(() => _saving = true);
    try {
      final userId = await _ensureUserId();
      final now = DateTime.now();
      final entryId = FirebaseFirestore.instance.collection('mood_entries').doc().id;
      final entry = MoodEntry(
        id: entryId,
        ownerId: userId,
        mood: _selectedMood!,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        triggers: _selectedTriggers.toList(),
        timestamp: now,
        createdAt: now,
        updatedAt: now,
      );
      await _moodService.createEntry(entry);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      final scheme = Theme.of(context).colorScheme;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Check-in saved. Great job keeping the habit!'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: scheme.primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final scheme = Theme.of(context).colorScheme;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save check-in: $e'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: scheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final rawBottom = MediaQuery.of(context).viewInsets.bottom;
    // Some OEM keyboards can temporarily report negative insets during transitions.
    final bottom = rawBottom.isNaN || rawBottom < 0 ? 0.0 : rawBottom;

    // Use DraggableScrollableSheet to prevent overflows on small screens and when the
    // keyboard is visible. This gives the bottom sheet a scrollable body with a
    // sensible max height.
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.98,
      builder: (context, scrollController) {
        return AnimatedPadding(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(bottom: bottom),
          child: SingleChildScrollView(
            controller: scrollController,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with subtle gradient
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 18),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        scheme.primary.withValues(alpha: 0.10),
                        scheme.tertiary.withValues(alpha: 0.10),
                      ],
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.mood, color: scheme.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Daily Check-In', style: textTheme.titleLarge),
                            const SizedBox(height: 2),
                            Text(
                              'Pick your mood, add context, and save in seconds.',
                              style: textTheme.labelMedium?.copyWith(
                                color: scheme.onSurface.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Mood', style: textTheme.titleMedium),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _moodChip('great', 'Great', Icons.sentiment_very_satisfied, scheme),
                          _moodChip('good', 'Good', Icons.sentiment_satisfied, scheme),
                          _moodChip('okay', 'Okay', Icons.sentiment_neutral, scheme),
                          _moodChip('low', 'Low', Icons.sentiment_dissatisfied, scheme),
                          _moodChip('bad', 'Bad', Icons.sentiment_very_dissatisfied, scheme),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text('What influenced this?', style: textTheme.titleMedium),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: _triggers.map((t) {
                          final sel = _selectedTriggers.contains(t);
                          return FilterChip(
                            label: Text(t),
                            selected: sel,
                            onSelected: (v) {
                              setState(() {
                                if (v) {
                                  _selectedTriggers.add(t);
                                } else {
                                  _selectedTriggers.remove(t);
                                }
                              });
                            },
                            showCheckmark: false,
                            avatar: Icon(
                              sel ? Icons.check_circle : Icons.circle_outlined,
                              size: 18,
                              color: sel ? scheme.onPrimary : scheme.onPrimaryContainer,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      Text('Notes (optional)', style: textTheme.titleMedium),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notesCtrl,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText: 'Add a quick note…',
                          filled: true,
                          fillColor: scheme.primaryContainer.withValues(alpha: 0.35),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SafeArea(
                        top: false,
                        child: Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _selectedMood == null || _saving ? null : _save,
                                icon: _saving
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: scheme.onPrimary,
                                        ),
                                      )
                                    : const Icon(Icons.check),
                                label: Text(_saving ? 'Saving…' : 'Save Check-In'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _moodChip(String key, String label, IconData icon, ColorScheme scheme) {
    final selected = _selectedMood == key;
    return ChoiceChip(
      selected: selected,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: selected ? scheme.onPrimary : scheme.onPrimaryContainer),
          const SizedBox(width: 8),
          Text(label),
        ],
      ),
      onSelected: (_) {
        setState(() => _selectedMood = key);
      },
      selectedColor: scheme.primary,
      labelStyle: TextStyle(
        color: selected ? scheme.onPrimary : scheme.onPrimaryContainer,
        fontWeight: FontWeight.w600,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      shape: StadiumBorder(
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.2)),
      ),
      showCheckmark: false,
    );
  }
}
