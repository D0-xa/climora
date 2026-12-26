import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/feedback_api.dart';
import 'package:climora/state/services.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/widgets/settings_group.dart';

class FeedbackScreen extends ConsumerStatefulWidget {
  const FeedbackScreen({super.key});

  @override
  ConsumerState<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends ConsumerState<FeedbackScreen> {
  final _form = GlobalKey<FormState>();
  final _message = TextEditingController();
  final _email = TextEditingController();
  FeedbackKind _kind = FeedbackKind.bug;
  Uint8List? _screenshot;
  bool _sending = false;

  @override
  void dispose() {
    _message.dispose();
    _email.dispose();
    super.dispose();
  }

  /// What is sent along, as shown on the screen.
  String get _about => switch (ref.read(appInfoProvider).value) {
    (:final version, :final system) => 'Climora $version, $system',
    null => 'Climora',
  };

  Future<void> _send() async {
    if (_sending || !_form.currentState!.validate()) return;
    setState(() => _sending = true);
    final messages = ScaffoldMessenger.of(context)..clearSnackBars();

    try {
      await ref
          .read(feedbackApiProvider)
          .send(
            kind: _kind,
            message: _message.text.trim(),
            email: _email.text.trim(),
            about: _about,
            screenshot: _screenshot,
          );
      messages.showSnackBar(
        const SnackBar(content: Text('Thank you. Your feedback was sent')),
      );
      if (mounted) Navigator.pop(context);
    } on FeedbackException catch (e) {
      messages.showSnackBar(
        SnackBar(
          content: Text(switch (e.failure) {
            FeedbackFailure.offline =>
              "Couldn't send it. Check your connection and try again",
            FeedbackFailure.tooMany =>
              'Too much feedback right now. Try again in an hour',
            FeedbackFailure.server => "Couldn't send it. Try again later",
          }),
        ),
      );
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _addScreenshot() async {
    final messages = ScaffoldMessenger.of(context)..clearSnackBars();
    try {
      final screenshot = await ref.read(pickScreenshotProvider)();
      if (mounted && screenshot != null) {
        setState(() => _screenshot = screenshot);
      }
    } on Exception catch (e) {
      debugPrint('Could not open a picture: ${e.runtimeType}');
      messages.showSnackBar(
        const SnackBar(content: Text("Couldn't open that picture")),
      );
    }
  }

  static String? _checkEmail(String? text) {
    final email = text?.trim() ?? '';
    return email.isEmpty || RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)
        ? null
        : 'Check this address, or leave it empty';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    ref.watch(appInfoProvider);

    return SettingsPage(
      title: 'Send feedback',
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final kind in FeedbackKind.values)
                    ChoiceChip(
                      label: Text(kind.label),
                      backgroundColor: colors.dialogTile,
                      selected: kind == _kind,
                      onSelected: (_) => setState(() => _kind = kind),
                    ),
                ],
              ),
              TextFormField(
                controller: _message,
                enabled: !_sending,
                minLines: 5,
                maxLines: 12,
                maxLength: FeedbackApi.maxLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: _decoration('Your message').copyWith(
                  helperText:
                      _kind == FeedbackKind.wrongWeather
                          ? 'Say which city, and what the weather is really like'
                          : null,
                  helperMaxLines: 3,
                ),
                validator:
                    (text) =>
                        text == null || text.trim().isEmpty
                            ? 'Write a message first'
                            : null,
              ),
              TextFormField(
                controller: _email,
                enabled: !_sending,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: _decoration('Email, if you want a reply'),
                validator: _checkEmail,
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _screenshotPart(),
              ),
              Text(
                'Sent with it: $_about',
                style: TextStyle(fontSize: 12, color: colors.muted),
              ),
              ElevatedButton(
                onPressed: _sending ? null : _send,
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: colors.onAccent,
                ),
                child: Text(_sending ? 'Sending…' : 'Send'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _screenshotPart() {
    final screenshot = _screenshot;
    if (screenshot == null) {
      return OutlinedButton.icon(
        onPressed: _sending ? null : _addScreenshot,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: const Text('Add a screenshot'),
      );
    }
    return Wrap(
      spacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.memory(
            screenshot,
            height: 140,
            semanticLabel: 'Your screenshot',
          ),
        ),
        TextButton.icon(
          onPressed: _sending ? null : () => setState(() => _screenshot = null),
          icon: const Icon(Icons.close),
          label: const Text('Remove'),
        ),
      ],
    );
  }

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label,
    alignLabelWithHint: true,
    filled: true,
    fillColor: context.colors.dialogTile,
    border: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    ),
  );
}
