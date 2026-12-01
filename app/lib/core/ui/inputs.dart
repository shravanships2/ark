import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';
import 'picture.dart';
import 'tap.dart';
import 'type.dart';

/// The decoration of a text field that sits inside an Arka box (.inp, .fld, .ta, .sf, .search): no line of
/// its own in any state, so focus shows only the cursor. The theme's outline is for Material's own fields;
/// without this a focused field draws a green outline around its text.
InputDecoration arkaBareDecoration({String? hint, TextStyle? hintStyle}) => InputDecoration(
      isCollapsed: true,
      isDense: true,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
      filled: false,
      contentPadding: EdgeInsets.zero,
      hintText: hint,
      hintStyle: hintStyle,
    );

/// .inp: a white 48 px text field with an optional icon before the text (a phone number, a name).
class ArkaInput extends StatelessWidget {
  const ArkaInput({
    super.key,
    required this.hint,
    this.controller,
    this.icon,
    this.keyboardType,
    this.obscure = false,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.enabled = true,
  });

  final String hint;
  final TextEditingController? controller;
  final IconData? icon;
  final TextInputType? keyboardType;
  final bool obscure;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.input)),
      child: Row(children: [
        if (icon != null) ...[ArkaGlyph(icon!, size: 18, color: ArkaColors.ink3, pictureSize: 24), const SizedBox(width: 10)],
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            obscureText: obscure,
            autofocus: autofocus,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            autofillHints: autofillHints,
            textCapitalization: textCapitalization,
            enabled: enabled,
            style: ArkaType.input,
            cursorColor: ArkaColors.tint,
            decoration: arkaBareDecoration(hint: hint, hintStyle: ArkaType.inputHint),
          ),
        ),
      ]),
    );
  }
}

/// .frm: a white card of fields (ArkaField), one under the other with a thin line between them.
class ArkaForm extends StatelessWidget {
  const ArkaForm({super.key, required this.children, this.margin = const EdgeInsets.symmetric(horizontal: 16)});

  final List<Widget> children;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < children.length; i++)
          if (i == children.length - 1)
            children[i]
          else
            DecoratedBox(
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: ArkaColors.sep2))),
              child: children[i],
            ),
      ]),
    );
  }
}

/// .fld: a label over a value inside an ArkaForm. Give [child] for a text field, or [value] (and
/// [onTap]) for a value that opens a picker; [placeholder] shows when there is no value yet; [unit]
/// is the gray word after a number (kW, ft).
class ArkaField extends StatelessWidget {
  const ArkaField({super.key, required this.label, this.child, this.value, this.placeholder, this.unit, this.trailing, this.onTap});

  final String label;
  final Widget? child;
  final String? value;
  final String? placeholder;
  final String? unit;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: ArkaType.fieldLabel),
        const SizedBox(height: 4),
        child ??
            Row(children: [
              Expanded(
                child: value == null || value!.isEmpty
                    ? Text(placeholder ?? '', style: ArkaType.fieldPlaceholder)
                    : Text.rich(TextSpan(children: [
                        TextSpan(text: value),
                        if (unit != null) TextSpan(text: ' $unit', style: ArkaType.fieldUnit),
                      ]), style: ArkaType.fieldValue),
              ),
              if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            ]),
      ]),
    );
    if (onTap == null) return body;
    return InkWell(onTap: onTap, child: body);
  }
}

/// A plain text field for an ArkaField's [child]: 16/22 medium, no box of its own. [inputFormatters] keep
/// what can be typed (digits only, a length).
class ArkaFieldText extends StatelessWidget {
  const ArkaFieldText({
    super.key,
    this.controller,
    this.hint,
    this.keyboardType,
    this.onChanged,
    this.textCapitalization = TextCapitalization.sentences,
    this.autofocus = false,
    this.inputFormatters,
  });

  final TextEditingController? controller;
  final String? hint;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final TextCapitalization textCapitalization;
  final bool autofocus;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      textCapitalization: textCapitalization,
      autofocus: autofocus,
      inputFormatters: inputFormatters,
      style: ArkaType.fieldValue,
      cursorColor: ArkaColors.tint,
      decoration: arkaBareDecoration(hint: hint, hintStyle: ArkaType.fieldPlaceholder),
    );
  }
}

/// .ta: a white text box for a note in the person's own words, 3 lines to start.
class ArkaTextArea extends StatelessWidget {
  const ArkaTextArea({super.key, required this.hint, this.controller, this.lines = 3, this.onChanged, this.autofocus = false, this.margin = EdgeInsets.zero});

  final String hint;
  final TextEditingController? controller;
  final int lines;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.panel)),
      child: TextField(
        controller: controller,
        minLines: lines,
        maxLines: lines + 4,
        onChanged: onChanged,
        autofocus: autofocus,
        textCapitalization: TextCapitalization.sentences,
        style: ArkaType.textArea,
        cursorColor: ArkaColors.tint,
        decoration: arkaBareDecoration(hint: hint, hintStyle: ArkaType.textArea.copyWith(color: ArkaColors.ink3)),
      ),
    );
  }
}

/// The switch on a cell (Sounds on Profile): 50 by 30, green when on, a white knob.
class ArkaSwitch extends StatelessWidget {
  const ArkaSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      child: ArkaTap(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 50,
          height: 30,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(color: value ? ArkaColors.tint : ArkaColors.grayButton, borderRadius: BorderRadius.circular(15)),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 200),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 2, offset: Offset(0, 1))],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
