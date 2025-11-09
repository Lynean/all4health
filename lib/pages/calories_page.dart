import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:all4health/openai/openai_config.dart';

class CaloriesPage extends StatefulWidget {
  const CaloriesPage({super.key});

  @override
  State<CaloriesPage> createState() => _CaloriesPageState();
}

class _CaloriesPageState extends State<CaloriesPage> with SingleTickerProviderStateMixin {
  // Calculator form controllers
  final _calcFormKey = GlobalKey<FormState>();
  final _ageCtrl = TextEditingController(text: '28');
  final _heightCtrl = TextEditingController(text: '175'); // cm
  final _weightCtrl = TextEditingController(text: '70'); // kg
  String _sex = 'Male';
  String _activity = 'Moderately active';

  double? _tdee;

  // Tracker form
  final _foodFormKey = GlobalKey<FormState>();
  final _foodNameCtrl = TextEditingController();
  final _foodKcalCtrl = TextEditingController();
  final List<_FoodEntry> _entries = [];
  double _goal = 2000;
  bool _aiBusy = false;
  Map<String, double> _savedFoods = {};

  late final AnimationController _controller;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 400))..forward();
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _loadSavedFoods();
  }

  @override
  void dispose() {
    _controller.dispose();
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _foodNameCtrl.dispose();
    _foodKcalCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSavedFoods() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('saved_foods');
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final map = <String, double>{};
        for (final entry in decoded.entries) {
          final k = entry.key;
          final v = entry.value;
          final d = (v is num) ? v.toDouble() : double.tryParse(v.toString());
          if (d != null && d > 0) map[k] = d;
        }
        setState(() => _savedFoods = map);
      }
    } catch (e) {
      // sanitize by clearing if corrupted
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('saved_foods');
    }
  }

  Future<void> _saveFoods() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonEncode(_savedFoods);
      await prefs.setString('saved_foods', data);
    } catch (_) {
      // ignore write errors silently
    }
  }

  Future<void> _openAiAnalyzeSheet() async {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    String query = _foodNameCtrl.text.trim();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        final nameCtrl = TextEditingController(text: query);
        FoodNutritionEstimate? estimate;
        String? error;
        bool busy = false;
        return StatefulBuilder(builder: (context, setSheetState) {
          Future<void> promptApiConfig() async {
            final apiKeyCtrl = TextEditingController();
            final endpointCtrl = TextEditingController(text: 'https://api.openai.com/v1');
            bool hide = true;

            // Try to prefill from clipboard to make pasting easy
            try {
              final clip = await Clipboard.getData('text/plain');
              if (clip != null && (clip.text ?? '').trim().startsWith('sk-')) {
                apiKeyCtrl.text = (clip.text ?? '').trim();
              }
            } catch (_) {}

            await showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Theme.of(context).colorScheme.surface,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              builder: (bctx) {
                final scheme = Theme.of(bctx).colorScheme;
                final textTheme = Theme.of(bctx).textTheme;
                return Padding(
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    top: 16,
                    bottom: MediaQuery.of(bctx).viewInsets.bottom + 20,
                  ),
                  child: StatefulBuilder(
                    builder: (context, setBottomState) {
                      Future<void> pasteFromClipboard() async {
                        try {
                          final data = await Clipboard.getData('text/plain');
                          final text = (data?.text ?? '').trim();
                          if (text.isNotEmpty) {
                            apiKeyCtrl.text = text;
                          }
                        } catch (_) {}
                      }

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: scheme.onSurface.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text('Set OpenAI API Key', style: textTheme.titleLarge),
                          const SizedBox(height: 8),
                          TextField(
                            controller: apiKeyCtrl,
                            obscureText: hide,
                            enableSuggestions: false,
                            autocorrect: false,
                            decoration: InputDecoration(
                              labelText: 'API Key',
                              hintText: 'sk-... your key',
                              suffixIcon: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Paste',
                                    onPressed: pasteFromClipboard,
                                    icon: const Icon(Icons.content_paste),
                                  ),
                                  IconButton(
                                    tooltip: hide ? 'Show' : 'Hide',
                                    onPressed: () => setBottomState(() => hide = !hide),
                                    icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: endpointCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Endpoint (optional)',
                              hintText: 'https://api.openai.com/v1',
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                final key = apiKeyCtrl.text.trim();
                                final ep = endpointCtrl.text.trim();
                                if (key.isEmpty) return;
                                // If endpoint is empty or equals the default OpenAI URL, clear any stored override
                                if (ep.isEmpty || ep == 'https://api.openai.com/v1') {
                                  await OpenAIConfig.save(apiKey: key);
                                  await OpenAIConfig.clearStoredEndpoint();
                                } else {
                                  await OpenAIConfig.save(apiKey: key, endpoint: ep);
                                }
                                if (context.mounted) Navigator.of(bctx).maybePop();
                                setSheetState(() => error = null);
                              },
                              icon: const Icon(Icons.save_alt),
                              label: const Text('Save'),
                            ),
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await OpenAIConfig.clearStoredEndpoint();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Endpoint reset. Using environment/default endpoint.')),
                                  );
                                }
                              },
                              icon: const Icon(Icons.refresh),
                              label: const Text('Reset endpoint to default'),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text('Stored on this device only. You can change it anytime.',
                              style: textTheme.labelSmall?.copyWith(color: scheme.onSurface.withValues(alpha: 0.7))),
                        ],
                      );
                    },
                  ),
                );
              },
            );
          }
          Future<void> runAnalyze() async {
            final text = nameCtrl.text.trim();
            if (text.isEmpty) {
              setSheetState(() => error = 'Please describe the food and amount.');
              return;
            }
            setSheetState(() {
              busy = true;
              error = null;
            });
            try {
              final client = OpenAIClient();
              final res = await client.estimateFoodCalories(text);
              setSheetState(() => estimate = res);
            } catch (e) {
              setSheetState(() => error = e.toString());
            } finally {
              setSheetState(() => busy = false);
            }
          }

        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            top: 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: scheme.onSurface.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(2)))) ,
              const SizedBox(height: 12),
              Text('Analyze food with AI ✨', style: textTheme.titleLarge),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Describe food and amount',
                  hintText: 'e.g., 1 medium banana or 2 slices whole-wheat bread',
                ),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => runAnalyze(),
              ),
              const SizedBox(height: 12),
              if (error != null) ...[
                Text(error!, style: textTheme.bodySmall?.copyWith(color: scheme.error)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: busy ? null : promptApiConfig,
                      icon: const Icon(Icons.vpn_key),
                      label: const Text('Enter API key'),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: busy ? null : runAnalyze,
                      child: const Text('Try again'),
                    )
                  ],
                ),
                const SizedBox(height: 8),
              ],
              if (estimate == null) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: busy ? null : runAnalyze,
                    icon: const Icon(Icons.auto_awesome),
                    label: Text(busy ? 'Analyzing…' : 'Analyze with AI'),
                  ),
                ),
                const SizedBox(height: 6),
                Text('We estimate calories and macros. You can revise before saving.', style: textTheme.labelSmall?.copyWith(color: scheme.onSurface.withValues(alpha: 0.7))),
              ] else ...[
                _AiResultCard(estimate: estimate!, onChanged: (e) => setSheetState(() => estimate = e)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close),
                        label: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final name = estimate!.name.isNotEmpty ? estimate!.name : nameCtrl.text.trim();
                          final kcal = estimate!.caloriesKcal;
                          setState(() {
                            _entries.add(_FoodEntry(name: name, kcal: kcal));
                            _foodNameCtrl.text = name;
                            _foodKcalCtrl.text = kcal.toStringAsFixed(0);
                          });
                          // cache for later reuse
                          _savedFoods[name] = kcal;
                          _saveFoods();
                          Navigator.of(context).maybePop();
                        },
                        icon: const Icon(Icons.save_alt),
                        label: const Text('Use this'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
        });
      },
    );
  }

  double _activityFactor(String label) {
    switch (label) {
      case 'Sedentary':
        return 1.2;
      case 'Lightly active':
        return 1.375;
      case 'Moderately active':
        return 1.55;
      case 'Very active':
        return 1.725;
      case 'Extra active':
        return 1.9;
      default:
        return 1.55;
    }
  }

  void _calculateTDEE() {
    if (!_calcFormKey.currentState!.validate()) return;
    final age = int.parse(_ageCtrl.text.trim());
    final height = double.parse(_heightCtrl.text.trim());
    final weight = double.parse(_weightCtrl.text.trim());
    // Mifflin-St Jeor
    final bmr = _sex == 'Male'
        ? (10 * weight + 6.25 * height - 5 * age + 5)
        : (10 * weight + 6.25 * height - 5 * age - 161);
    final tdee = bmr * _activityFactor(_activity);
    setState(() {
      _tdee = tdee;
      // If user hasn't customized goal, align goal to nearest 50 of TDEE
      _goal = (tdee / 50).round() * 50;
    });
  }

  double get _totalKcal => _entries.fold(0.0, (sum, e) => sum + e.kcal);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final progress = (_totalKcal / _goal).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text('Calories', style: textTheme.titleLarge),
      ),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fade,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Daily Needs Calculator 🔢', style: textTheme.titleMedium),
                      const SizedBox(height: 12),
                      Form(
                        key: _calcFormKey,
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _ageCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(labelText: 'Age (years)'),
                                    validator: (v) {
                                      final n = int.tryParse(v?.trim() ?? '');
                                      if (n == null || n < 10 || n > 100) return 'Enter 10–100';
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _heightCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(labelText: 'Height (cm)'),
                                    validator: (v) {
                                      final n = double.tryParse(v?.trim() ?? '');
                                      if (n == null || n < 120 || n > 230) return '120–230 cm';
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _weightCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(labelText: 'Weight (kg)'),
                                    validator: (v) {
                                      final n = double.tryParse(v?.trim() ?? '');
                                      if (n == null || n < 35 || n > 250) return '35–250 kg';
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: _activity,
                                    decoration: const InputDecoration(labelText: 'Activity'),
                                     isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(value: 'Sedentary', child: Text('Sedentary')),
                                      DropdownMenuItem(value: 'Lightly active', child: Text('Lightly active')),
                                      DropdownMenuItem(value: 'Moderately active', child: Text('Moderately active')),
                                      DropdownMenuItem(value: 'Very active', child: Text('Very active')),
                                      DropdownMenuItem(value: 'Extra active', child: Text('Extra active')),
                                    ],
                                    onChanged: (v) => setState(() => _activity = v ?? _activity),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Wrap(
                                spacing: 8,
                                children: [
                                  ChoiceChip(
                                    label: const Text('Male'),
                                    selected: _sex == 'Male',
                                    onSelected: (_) => setState(() => _sex = 'Male'),
                                  ),
                                  ChoiceChip(
                                    label: const Text('Female'),
                                    selected: _sex == 'Female',
                                    onSelected: (_) => setState(() => _sex = 'Female'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _calculateTDEE,
                                icon: const Icon(Icons.calculate),
                                label: const Text('Calculate Needs'),
                              ),
                            ),
                            const SizedBox(height: 8),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              child: _tdee == null
                                  ? const SizedBox.shrink()
                                  : _CalcResult(tdee: _tdee!, onApplyGoal: (g) => setState(() => _goal = g)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Today\'s Intake 🥗', style: textTheme.titleMedium),
                                const SizedBox(height: 6),
                                Text(
                                  '${_totalKcal.toStringAsFixed(0)} / ${_goal.toStringAsFixed(0)} kcal',
                                  style: textTheme.bodyLarge,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Clear all',
                            onPressed: _entries.isEmpty
                                ? null
                                : () => setState(() => _entries.clear()),
                            icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 10,
                          backgroundColor: scheme.primaryContainer.withValues(alpha: 0.5),
                          valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Form(
                        key: _foodFormKey,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextFormField(
                                controller: _foodNameCtrl,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'Food name',
                                  hintText: 'e.g., Oatmeal',
                                ),
                                validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: _foodKcalCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Calories',
                                  hintText: 'kcal',
                                ),
                                validator: (v) {
                                  final n = double.tryParse(v?.trim() ?? '');
                                  if (n == null || n <= 0 || n > 4000) return '1–4000';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton.icon(
                              onPressed: () {
                                if (!_foodFormKey.currentState!.validate()) return;
                                final entry = _FoodEntry(
                                  name: _foodNameCtrl.text.trim(),
                                  kcal: double.parse(_foodKcalCtrl.text.trim()),
                                );
                                setState(() {
                                  _entries.add(entry);
                                  _foodNameCtrl.clear();
                                  _foodKcalCtrl.clear();
                                });
                              },
                              icon: const Icon(Icons.add),
                              label: const Text('Add'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _aiBusy ? null : _openAiAnalyzeSheet,
                          icon: const Icon(Icons.auto_awesome),
                          label: const Text('Analyze with AI'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: _entries.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                child: Text(
                                  'No items yet. Add your first meal or snack.',
                                  style: textTheme.bodyMedium?.copyWith(color: scheme.onSurface.withValues(alpha: 0.7)),
                                ),
                              )
                            : ListView.separated(
                                key: ValueKey(_entries.length),
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _entries.length,
                                separatorBuilder: (_, __) => Divider(height: 12, color: scheme.onSurface.withValues(alpha: 0.08)),
                                itemBuilder: (context, index) {
                                  final e = _entries[index];
                                  return Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(e.name, style: textTheme.bodyLarge),
                                            const SizedBox(height: 2),
                                            Text('${e.kcal.toStringAsFixed(0)} kcal', style: textTheme.labelMedium?.copyWith(color: scheme.onSurface.withValues(alpha: 0.7))),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Remove',
                                        onPressed: () => setState(() => _entries.removeAt(index)),
                                        icon: const Icon(Icons.close),
                                      ),
                                    ],
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: 0.06),
            scheme.tertiary.withValues(alpha: 0.06),
          ],
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }
}

class _CalcResult extends StatelessWidget {
  const _CalcResult({required this.tdee, required this.onApplyGoal});
  final double tdee;
  final ValueChanged<double> onApplyGoal;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final maintenance = tdee;
    final mildCut = tdee - 250;
    final moderateCut = tdee - 500;
    final mildSurplus = tdee + 250;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Estimated TDEE: ${maintenance.toStringAsFixed(0)} kcal', style: textTheme.bodyLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _GoalChip(label: 'Maintain', value: maintenance, onTap: onApplyGoal),
              _GoalChip(label: 'Mild cut (−250)', value: mildCut, onTap: onApplyGoal),
              _GoalChip(label: 'Moderate cut (−500)', value: moderateCut, onTap: onApplyGoal),
              _GoalChip(label: 'Mild surplus (+250)', value: mildSurplus, onTap: onApplyGoal),
            ],
          ),
          const SizedBox(height: 8),
          Text('Pick a goal to apply ↓', style: textTheme.labelMedium?.copyWith(color: scheme.onSurface.withValues(alpha: 0.7))),
        ],
      ),
    );
  }
}

class _GoalChip extends StatelessWidget {
  const _GoalChip({required this.label, required this.value, required this.onTap});
  final String label;
  final double value;
  final ValueChanged<double> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => onTap(value),
      child: Container(
        decoration: BoxDecoration(
          color: scheme.primaryContainer.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(22),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.flag, size: 18, color: scheme.onPrimaryContainer),
            const SizedBox(width: 8),
            Text('$label • ${value.toStringAsFixed(0)}', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.onPrimaryContainer)),
          ],
        ),
      ),
    );
  }
}

class _FoodEntry {
  _FoodEntry({required this.name, required this.kcal});
  final String name;
  final double kcal;
}

class _AiResultCard extends StatefulWidget {
  const _AiResultCard({required this.estimate, this.onChanged});
  final FoodNutritionEstimate estimate;
  final ValueChanged<FoodNutritionEstimate>? onChanged;

  @override
  State<_AiResultCard> createState() => _AiResultCardState();
}

class _AiResultCardState extends State<_AiResultCard> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _kcalCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.estimate.name);
    _kcalCtrl = TextEditingController(text: widget.estimate.caloriesKcal.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _kcalCtrl.dispose();
    super.dispose();
  }

  void _notify() {
    if (widget.onChanged != null) {
      final kcal = double.tryParse(_kcalCtrl.text.trim()) ?? widget.estimate.caloriesKcal;
      widget.onChanged!(FoodNutritionEstimate(
        name: _nameCtrl.text.trim().isEmpty ? widget.estimate.name : _nameCtrl.text.trim(),
        serving: widget.estimate.serving,
        grams: widget.estimate.grams,
        caloriesKcal: kcal,
        proteinG: widget.estimate.proteinG,
        carbsG: widget.estimate.carbsG,
        fatG: widget.estimate.fatG,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: scheme.primaryContainer.withValues(alpha: 0.25),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Estimated serving: ${widget.estimate.serving} • ${widget.estimate.grams.toStringAsFixed(0)} g', style: textTheme.labelMedium),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Name'),
                  onChanged: (_) => _notify(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _kcalCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Calories (kcal)'),
                  onChanged: (_) => _notify(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _macroChip(context, Icons.fitness_center, 'Protein', '${widget.estimate.proteinG.toStringAsFixed(1)} g'),
              _macroChip(context, Icons.bubble_chart, 'Carbs', '${widget.estimate.carbsG.toStringAsFixed(1)} g'),
              _macroChip(context, Icons.oil_barrel, 'Fat', '${widget.estimate.fatG.toStringAsFixed(1)} g'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _macroChip(BuildContext context, IconData icon, String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.tertiary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: scheme.onTertiary),
          const SizedBox(width: 6),
          Text('$label: $value', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.onSurface)),
        ],
      ),
    );
  }
}
