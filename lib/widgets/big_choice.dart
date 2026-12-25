import 'package:flutter/material.dart';

/// Large, picture-led controls for the screens people open alone and without
/// reading much: a mandali's front door, and the More page.

/// One thing that can be done, as a card big enough to tap without aiming.
class BigActionCard extends StatelessWidget {
  const BigActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.help,
    this.strong = false,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? help;
  final VoidCallback onTap;

  /// Filled with the app's colour: for the one most people came for.
  final bool strong;

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onCard = strong ? scheme.onPrimary : scheme.onSurface;
    return Material(
      color: strong ? scheme.primary : scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: strong
                    ? scheme.onPrimary.withValues(alpha: 0.2)
                    : scheme.primaryContainer,
                child: Icon(
                  icon,
                  size: 30,
                  color: strong ? scheme.onPrimary : scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: onCard,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    if (help != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        help!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: strong ? onCard : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ??
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 18,
                    color: onCard,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class Choice<T> {
  const Choice(this.value, this.label, {this.icon, this.mark})
    : assert(icon != null || mark != null);

  final T value;
  final String label;
  final IconData? icon;

  /// A letter in place of an icon: अ and A say "Nepali" and "English" to
  /// somebody who can read neither word.
  final String? mark;
}

/// Pick one of two or three, side by side. The one in use has a tick and a
/// border, so it does not depend on seeing the colour.
class ChoiceButtons<T> extends StatelessWidget {
  const ChoiceButtons({
    super.key,
    required this.choices,
    required this.selected,
    required this.onChanged,
  });

  final List<Choice<T>> choices;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, c) in choices.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(child: _button(context, c)),
        ],
      ],
    ),
  );

  Widget _button(BuildContext context, Choice<T> c) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final on = c.value == selected;
    final ink = on ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? scheme.primaryContainer : scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: on ? scheme.primary : Colors.transparent,
            width: 2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onChanged(c.value),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 32,
                      child: FittedBox(
                        child: c.icon != null
                            ? Icon(c.icon, size: 30, color: ink)
                            : Text(
                                c.mark!,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Shrinks rather than breaking a word in half when the
                    // phone's text is turned right up.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        c.label,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: ink,
                          fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (on)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Icon(
                    Icons.check_circle,
                    size: 20,
                    color: scheme.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The one button at the foot of a screen, full width.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });

  final String label;
  final IconData? icon;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 60),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: busy
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 24),
                  const SizedBox(width: 10),
                ],
                Flexible(child: Text(label, textAlign: TextAlign.center)),
              ],
            ),
    ),
  );
}
