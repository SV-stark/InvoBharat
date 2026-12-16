import 'package:material_ui/material_ui.dart';

class CustomColorPickerDialog extends StatefulWidget {
  final Color initialColor;

  const CustomColorPickerDialog({super.key, required this.initialColor});

  @override
  State<CustomColorPickerDialog> createState() =>
      _CustomColorPickerDialogState();
}

class _CustomColorPickerDialogState extends State<CustomColorPickerDialog> {
  late Color _currentColor;
  late double _hue;
  late double _saturation;
  late double _lightness;
  final TextEditingController _hexController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _currentColor = widget.initialColor;
    _updateHslFromColor(_currentColor);
    _updateHexText(_currentColor);
  }

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  void _updateHslFromColor(final Color color) {
    final hsl = HSLColor.fromColor(color);
    _hue = hsl.hue;
    _saturation = hsl.saturation;
    _lightness = hsl.lightness;
  }

  void _updateHexText(final Color color) {
    final r = (color.r * 255.0)
        .round()
        .clamp(0, 255)
        .toRadixString(16)
        .padLeft(2, '0');
    final g = (color.g * 255.0)
        .round()
        .clamp(0, 255)
        .toRadixString(16)
        .padLeft(2, '0');
    final b = (color.b * 255.0)
        .round()
        .clamp(0, 255)
        .toRadixString(16)
        .padLeft(2, '0');
    _hexController.text = '#$r$g$b'.toUpperCase();
  }

  void _onHslChanged() {
    setState(() {
      _currentColor = HSLColor.fromAHSL(
        1.0,
        _hue,
        _saturation,
        _lightness,
      ).toColor();
      _updateHexText(_currentColor);
    });
  }

  void _onColorSelected(final Color color) {
    setState(() {
      _currentColor = color;
      _updateHslFromColor(color);
      _updateHexText(color);
    });
  }

  void _onHexChanged(final String val) {
    final cleanHex = val.replaceAll('#', '').trim();
    if (cleanHex.length == 6) {
      final intVal = int.tryParse(cleanHex, radix: 16);
      if (intVal != null) {
        setState(() {
          _currentColor = Color(intVal | 0xFF000000);
          _updateHslFromColor(_currentColor);
        });
      }
    }
  }

  @override
  Widget build(final BuildContext context) {
    const presetGridColors = [
      Colors.red,
      Colors.pink,
      Colors.purple,
      Colors.deepPurple,
      Colors.indigo,
      Colors.blue,
      Colors.lightBlue,
      Colors.cyan,
      Colors.teal,
      Colors.green,
      Colors.lightGreen,
      Colors.lime,
      Colors.yellow,
      Colors.amber,
      Colors.orange,
      Colors.deepOrange,
      Colors.brown,
      Colors.grey,
      Colors.blueGrey,
      Colors.black,
    ];

    return AlertDialog(
      title: const Text("Select Custom Color"),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: _currentColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey.shade400),
                    boxShadow: [
                      BoxShadow(
                        color: _currentColor.withValues(alpha: 0.3),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextField(
                    controller: _hexController,
                    decoration: const InputDecoration(
                      labelText: "HEX Code",
                      hintText: "#RRGGBB",
                      border: OutlineInputBorder(),
                    ),
                    onChanged: _onHexChanged,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              "Hue: ${_hue.round()}°",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Slider(
              value: _hue,
              max: 360.0,
              activeColor: Colors.red,
              onChanged: (final val) {
                setState(() {
                  _hue = val;
                  _onHslChanged();
                });
              },
            ),
            Text(
              "Saturation: ${(_saturation * 100).round()}%",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Slider(
              value: _saturation,
              onChanged: (final val) {
                setState(() {
                  _saturation = val;
                  _onHslChanged();
                });
              },
            ),
            Text(
              "Lightness: ${(_lightness * 100).round()}%",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Slider(
              value: _lightness,
              onChanged: (final val) {
                setState(() {
                  _lightness = val;
                  _onHslChanged();
                });
              },
            ),
            const SizedBox(height: 16),
            const Text(
              "Presets",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: presetGridColors.map((final color) {
                final isSelected = color.toARGB32() == _currentColor.toARGB32();
                return GestureDetector(
                  onTap: () => _onColorSelected(color),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: isSelected
                          ? Border.all(width: 3, color: Colors.white)
                          : Border.all(color: Colors.grey.shade300),
                      boxShadow: isSelected
                          ? [
                              const BoxShadow(
                                color: Colors.black26,
                                blurRadius: 4,
                                spreadRadius: 1,
                              ),
                            ]
                          : null,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _currentColor),
          child: const Text("Select"),
        ),
      ],
    );
  }
}
