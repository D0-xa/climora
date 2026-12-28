import 'package:material_ui/material_ui.dart';

import 'package:climora/theme/climora_colors.dart';

import 'layout.dart';
import 'system_bars.dart';

/// A page of settings: a centred column that scrolls.
class SettingsPage extends StatelessWidget {
  const SettingsPage({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.colors.dialog,
    appBar: AppBar(
      backgroundColor: context.colors.dialog,
      scrolledUnderElevation: 2,
      title: Text(title),
    ),
    body: SystemBarBackdrop(
      color: context.colors.dialog,
      hasAppBar: true,
      child: SingleChildScrollView(
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: sectionGap,
                children: children,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Rows that belong together, with rounded outer corners.
///
/// Each is a Material, not a coloured Container: list tiles paint their ripples
/// on the nearest Material, so a Container would hide them.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    required this.title,
    required this.children,
    this.trailing,
    super.key,
  });

  final String title;

  /// A button beside the title.
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    const outer = Radius.circular(20);
    const inner = Radius.circular(4);

    return Section(
      title: title,
      trailing: trailing,
      child: Column(
        // A short text would otherwise make its card narrow.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 2,
        children: [
          for (final (i, child) in children.indexed)
            Material(
              color: context.colors.dialogTile,
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.vertical(
                top: i == 0 ? outer : inner,
                bottom: i == children.length - 1 ? outer : inner,
              ),
              child: child,
            ),
        ],
      ),
    );
  }
}

class SettingsTile extends StatelessWidget {
  const SettingsTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, size: 22, color: context.colors.dialogIcon),
    title: Text(title, style: Theme.of(context).textTheme.titleSmall),
    subtitle: switch (subtitle) {
      final text? => Text(text, style: const TextStyle(fontSize: 12)),
      null => null,
    },
    onTap: onTap,
  );
}

class SettingsSwitch extends StatelessWidget {
  const SettingsSwitch({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    secondary: Icon(icon, size: 22, color: context.colors.dialogIcon),
    title: Text(title, style: Theme.of(context).textTheme.titleSmall),
    subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
    value: value,
    onChanged: onChanged,
  );
}

/// A row that shows the current choice, and lists the others when tapped.
class SettingsChoice<T extends Object> extends StatelessWidget {
  const SettingsChoice({
    required this.icon,
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
    super.key,
  });

  final IconData icon;
  final String title;
  final T value;

  /// The name of each, in the order to list them.
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  Future<void> _choose(BuildContext context) async {
    final choice = await showDialog<T>(
      context: context,
      builder:
          (context) => SimpleDialog(
            backgroundColor: context.colors.dialogTile,
            title: Text(title),
            children: [
              RadioGroup<T>(
                groupValue: value,
                onChanged: (choice) => Navigator.pop(context, choice),
                child: Column(
                  children: [
                    for (final MapEntry(:key, value: name) in options.entries)
                      RadioListTile<T>(value: key, title: Text(name)),
                  ],
                ),
              ),
            ],
          ),
    );
    if (choice != null) onChanged(choice);
  }

  @override
  Widget build(BuildContext context) => SettingsTile(
    icon: icon,
    title: title,
    subtitle: options[value],
    onTap: () => _choose(context),
  );
}
