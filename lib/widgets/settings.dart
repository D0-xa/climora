import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/models/units.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';

const Map<String, Color> colorfulWords = {
  'l': Colors.red,
  'i': Colors.yellow,
  'm': Colors.blueAccent,
  'o': Colors.green,
  'r': Colors.deepOrangeAccent,
  'a': Colors.orangeAccent,
};
const TextStyle _style = TextStyle(fontSize: 12.0);

class SettingsDialog extends ConsumerStatefulWidget {
  const SettingsDialog({super.key});

  @override
  ConsumerState<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends ConsumerState<SettingsDialog> {
  bool _choosingUnits = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final title = Theme.of(context).textTheme.titleSmall;
    final units = ref.watch(unitsProvider);

    return AlertDialog.adaptive(
      alignment: const Alignment(0, -0.84),
      insetPadding: const EdgeInsets.all(16),
      iconPadding: const EdgeInsets.only(left: 10, top: 2),
      contentPadding: const EdgeInsets.fromLTRB(8, 6, 8, 16),
      clipBehavior: Clip.hardEdge,
      backgroundColor: colors.dialog,
      scrollable: true,
      icon: Row(
        children: [
          IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: 'C',
                children: [
                  for (final MapEntry(key: letter, value: color)
                      in colorfulWords.entries)
                    TextSpan(text: letter, style: TextStyle(color: color)),
                ],
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.blue,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          // Balances the close button, to keep the name centred.
          const SizedBox(width: 58),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            _Tile(
              top: 24,
              child: ListTile(
                isThreeLine: true,
                leading: const _Avatar(),
                title: Text('Emmanuel Chidiebere', style: title),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('emmanuelchidi@climora.com', style: _style),
                    const SizedBox(height: 18),
                    OutlinedButton(
                      onPressed: () {},
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        foregroundColor:
                            Theme.of(context).colorScheme.onSurface,
                      ),
                      child: const Text('Manage your Climora Account'),
                    ),
                  ],
                ),
              ),
            ),
            _Tile(
              child: Column(
                children: [
                  ListTile(
                    leading: _icon(Icons.thermostat_outlined),
                    title: Text('Temperature units', style: title),
                    subtitle: Text(_unitName(units), style: _style),
                    trailing: AnimatedRotation(
                      turns: _choosingUnits ? -0.5 : 0,
                      duration: Durations.medium2,
                      child: const Icon(Icons.arrow_drop_down_circle_outlined),
                    ),
                    onTap:
                        () => setState(() => _choosingUnits = !_choosingUnits),
                  ),
                  AnimatedSize(
                    duration: Durations.medium2,
                    alignment: Alignment.topCenter,
                    curve: Curves.easeInOut,
                    child:
                        _choosingUnits
                            ? RadioGroup<UnitSystem>(
                              groupValue: units,
                              onChanged:
                                  (value) => ref
                                      .read(unitsProvider.notifier)
                                      .set(value!),
                              child: Column(
                                children: [
                                  for (final value in UnitSystem.values)
                                    RadioListTile.adaptive(
                                      title: Text(_unitName(value)),
                                      value: value,
                                    ),
                                ],
                              ),
                            )
                            : const SizedBox(width: double.infinity),
                  ),
                ],
              ),
            ),
            _Tile(
              bottom: 24,
              child: ListTile(
                leading: _icon(Icons.feedback_outlined),
                title: Text('Send feedback', style: title),
              ),
            ),
            const SizedBox(height: 10),
            const Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 18,
              children: [
                Text('Privacy Policy', style: _style),
                Text('•'),
                Text('Terms of Service', style: _style),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _icon(IconData icon) => SizedBox(
    width: 40,
    child: Icon(icon, size: 20, color: context.colors.dialogIcon),
  );

  static String _unitName(UnitSystem units) => switch (units) {
    UnitSystem.metric => 'Celsius',
    UnitSystem.imperial => 'Fahrenheit',
  };
}

/// One block of the dialog.
///
/// A Material, not a coloured Container: list tiles paint their ripples on the
/// nearest Material, so a Container would hide them.
class _Tile extends StatelessWidget {
  const _Tile({required this.child, this.top = 2, this.bottom = 2});

  final Widget child;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.dialogTile,
    clipBehavior: Clip.antiAlias,
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(top),
      bottom: Radius.circular(bottom),
    ),
    child: child,
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) => Stack(
    alignment: AlignmentDirectional.bottomEnd,
    children: [
      const CircleAvatar(
        backgroundImage: AssetImage('assets/images/avatar.jpeg'),
      ),
      CircleAvatar(
        backgroundColor: context.colors.dialogTile,
        radius: 9,
        child: const Icon(Icons.camera_alt_rounded, size: 13),
      ),
    ],
  );
}
