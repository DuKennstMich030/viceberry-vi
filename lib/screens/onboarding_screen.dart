import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../providers/session_profile_provider.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    required this.onCompleted,
    super.key,
  });

  final VoidCallback onCompleted;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  late final TextEditingController _nameController;
  CharacterFocus _characterFocus = CharacterFocus.both;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(sessionProfileProvider);
    _nameController = TextEditingController(text: profile.playerName);
    _characterFocus = profile.characterFocus;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      await ref.read(sessionProfileProvider.notifier).completeOnboarding(
            playerName: name,
            characterFocus: _characterFocus,
          );
      if (mounted) widget.onCompleted();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Profil konnte nicht gespeichert werden: $error'),
          ),
        );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canContinue = _nameController.text.trim().isNotEmpty && !_isSaving;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/vice_beach_bg.jpg',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => const ColoredBox(
              color: Color(0xFF160B28),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66160B28),
                  Color(0xCC160B28),
                  Color(0xF20A0710),
                ],
                stops: [0, 0.44, 1],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        AppConfig.appNameUpper,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: const Color(0xFFFF70C8),
                          letterSpacing: 4,
                          shadows: const [
                            Shadow(
                              color: Color(0xAAFF31B2),
                              blurRadius: 24,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppConfig.tagline,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 54),
                      Text(
                        'Willkommen bei ${AppConfig.appName}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontSize: 28,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 30),
                      Text(
                        'Wie sollen wir dich nennen?',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _completeOnboarding(),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.person_outline),
                          hintText: 'Spielername',
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Charakter-Fokus',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<CharacterFocus>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: CharacterFocus.lucia,
                            label: Text('Lucia'),
                          ),
                          ButtonSegment(
                            value: CharacterFocus.jason,
                            label: Text('Jason'),
                          ),
                          ButtonSegment(
                            value: CharacterFocus.both,
                            label: Text('Beide'),
                          ),
                        ],
                        selected: {_characterFocus},
                        onSelectionChanged: (selection) {
                          setState(() => _characterFocus = selection.first);
                        },
                      ),
                      const SizedBox(height: 28),
                      FilledButton(
                        onPressed: canContinue ? _completeOnboarding : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          child: _isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Field OS starten'),
                        ),
                      ),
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
}
