import 'package:flutter/material.dart';

class AutocompleteTextField extends StatefulWidget {
  const AutocompleteTextField({
    super.key,
    required this.controller,
    required this.optionsBuilder,
    required this.labelText,
    this.hintText,
    this.textCapitalization = TextCapitalization.words,
    this.validator,
    this.onChanged,
    this.onSelected,
  });

  final TextEditingController controller;
  final Iterable<String> Function(TextEditingValue) optionsBuilder;
  final String labelText;
  final String? hintText;
  final TextCapitalization textCapitalization;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSelected;

  @override
  State<AutocompleteTextField> createState() => _AutocompleteTextFieldState();
}

class _AutocompleteTextFieldState extends State<AutocompleteTextField> {
  final FocusNode _focusNode = FocusNode();
  List<String> _suggestions = [];
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant AutocompleteTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onFocusChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_focusNode.hasFocus) {
        _updateSuggestions();
      } else {
        setState(() {
          _showSuggestions = false;
        });
      }
    });
  }

  void _onTextChanged() {
    if (_focusNode.hasFocus) {
      _updateSuggestions();
    }
  }

  void _updateSuggestions() {
    final query = widget.controller.text.trim();
    final opts = (query.isEmpty
            ? widget.optionsBuilder(widget.controller.value).take(15)
            : widget.optionsBuilder(widget.controller.value).take(20))
        .toList();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _suggestions = opts;
        _showSuggestions = _focusNode.hasFocus && opts.isNotEmpty;
      });
    });
  }

  void _selectSuggestion(String item) {
    widget.controller.text = item;
    widget.controller.selection = TextSelection.fromPosition(
      TextPosition(offset: item.length),
    );
    widget.onSelected?.call(item);
    widget.onChanged?.call(item);
    setState(() {
      _showSuggestions = false;
    });
    _focusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: widget.controller,
          focusNode: _focusNode,
          textCapitalization: widget.textCapitalization,
          decoration: InputDecoration(
            labelText: widget.labelText,
            hintText: widget.hintText,
            border: const OutlineInputBorder(),
            suffixIcon: widget.controller.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () {
                      widget.controller.clear();
                      widget.onChanged?.call('');
                      _updateSuggestions();
                    },
                  )
                : null,
          ),
          validator: widget.validator,
          onChanged: widget.onChanged,
        ),
        if (_showSuggestions && _suggestions.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            constraints: const BoxConstraints(maxHeight: 180),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.blue.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ListView.separated(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              itemCount: _suggestions.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final suggestion = _suggestions[index];
                return InkWell(
                  onTap: () => _selectSuggestion(suggestion),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Text(
                      suggestion,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
