import 'package:flutter/material.dart';
import 'package:all4health/pages/calories_page.dart';
import 'package:all4health/pages/check_in_sheet.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          'Mood Tracker',
          style: textTheme.titleLarge,
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 600;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            scheme.primary.withValues(alpha: 0.08),
                            scheme.tertiary.withValues(alpha: 0.08),
                          ],
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(isWide ? 40 : 24),
                        child: FadeTransition(
                          opacity: _fade,
                          child: SlideTransition(
                            position: _slide,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'How are you feeling today?',
                                  style: isWide
                                      ? textTheme.displaySmall
                                      : textTheme.headlineLarge,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Check in daily to spot patterns and support your mental wellbeing.',
                                  style: textTheme.bodyLarge?.copyWith(
                                    color: scheme.onSurface.withValues(alpha: 0.7),
                                  ),
                                ),
                                const SizedBox(height: 28),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: const [
                                    _MoodPreview(icon: Icons.sentiment_very_satisfied, label: 'Great'),
                                    _MoodPreview(icon: Icons.sentiment_satisfied, label: 'Good'),
                                    _MoodPreview(icon: Icons.sentiment_neutral, label: 'Okay'),
                                    _MoodPreview(icon: Icons.sentiment_dissatisfied, label: 'Low'),
                                    _MoodPreview(icon: Icons.sentiment_very_dissatisfied, label: 'Bad'),
                                  ],
                                ),
                                const SizedBox(height: 32),
                                SizedBox(
                                  width: isWide ? 280 : double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: () async {
                                      await showModalBottomSheet<bool>(
                                        context: context,
                                        useSafeArea: true,
                                        isScrollControlled: true,
                                        backgroundColor: Theme.of(context).colorScheme.surface,
                                        shape: const RoundedRectangleBorder(
                                          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                                        ),
                                        builder: (_) => const CheckInSheet(),
                                      );
                                    },
                                    icon: const Icon(Icons.mood),
                                    label: const Text('Start Check-In'),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: isWide ? 280 : double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(builder: (_) => const CaloriesPage()),
                                      );
                                    },
                                    icon: const Icon(Icons.local_fire_department),
                                    label: const Text('Open Calories Tracker'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.calendar_month, size: 18, color: scheme.onSurface.withValues(alpha: 0.7)),
                      const SizedBox(width: 8),
                      Text(
                        'Build a habit with quick daily check-ins',
                        style: textTheme.labelMedium?.copyWith(
                          color: scheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MoodPreview extends StatelessWidget {
  const _MoodPreview({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(22),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: scheme.onPrimaryContainer, size: 18),
          const SizedBox(width: 8),
          Text(
            label,
            style: textTheme.labelLarge?.copyWith(color: scheme.onPrimaryContainer),
          ),
        ],
      ),
    );
  }
}
