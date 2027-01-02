import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_labeled_field.dart';

/// Opens the hidden "Server address" dialog (`CONTRACT.md` section 6.5) so a
/// changed face service URL never requires rebuilding the APK.
Future<void> showServerAddressDialog(
  BuildContext context, {
  required ServerAddressStore store,
  required String defaultBaseUrl,
  Set<String> allowedOverrideHosts = const <String>{},
  bool allowOverride = true,
}) async {
  final resolver = FaceApiEndpointResolver(
    store: store,
    defaultBaseUrl: defaultBaseUrl,
    allowedOverrideHosts: allowedOverrideHosts,
    allowOverride: allowOverride,
  );
  final existingOverride = await store.readOverride();
  if (!context.mounted) {
    return;
  }

  final initialValue = (existingOverride != null && existingOverride.isNotEmpty)
      ? existingOverride
      : resolver.defaultBaseUrl;

  final result = await showDialog<_ServerAddressDialogAction>(
    context: context,
    builder: (dialogContext) => _ServerAddressDialog(
      initialValue: initialValue,
      defaultBaseUrl: resolver.defaultBaseUrl,
      resolver: resolver,
    ),
  );

  if (!context.mounted || result == null) {
    return;
  }

  final message = result == _ServerAddressDialogAction.saved
      ? 'Server address saved.'
      : 'Server address reset to build default.';
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

enum _ServerAddressDialogAction { saved, reset }

class _ServerAddressDialog extends StatefulWidget {
  const _ServerAddressDialog({
    required this.initialValue,
    required this.defaultBaseUrl,
    required this.resolver,
  });

  final String initialValue;
  final String defaultBaseUrl;
  final FaceApiEndpointResolver resolver;

  @override
  State<_ServerAddressDialog> createState() => _ServerAddressDialogState();
}

class _ServerAddressDialogState extends State<_ServerAddressDialog> {
  late final TextEditingController _controller;
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      await widget.resolver.saveOverride(_controller.text);
      if (mounted) {
        Navigator.of(context).pop(_ServerAddressDialogAction.saved);
      }
    } on ArgumentError catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = error.message?.toString() ?? 'Invalid server address.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = 'Could not save server address.';
        });
      }
    }
  }

  Future<void> _handleReset() async {
    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      await widget.resolver.resetToDefault();
      if (mounted) {
        Navigator.of(context).pop(_ServerAddressDialogAction.reset);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = 'Could not reset server address.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final defaultLabel = widget.defaultBaseUrl.isEmpty
        ? 'Not set'
        : widget.defaultBaseUrl;
    return AlertDialog(
      title: const Text('Server address'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Build default: $defaultLabel',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            SizedBox(height: tokens.spaceMd),
            SfgLabeledField(
              label: 'Face service URL',
              fieldKey: const Key('server_address_field'),
              controller: _controller,
              keyboardType: TextInputType.url,
              autocorrect: false,
              enableSuggestions: false,
              hintText: 'https://example.ngrok-free.app',
              errorText: _errorText,
              onSubmitted: (_) => _saving ? null : _handleSave(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('server_address_reset_button'),
          onPressed: _saving ? null : _handleReset,
          child: const Text('Reset'),
        ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('server_address_save_button'),
          onPressed: _saving ? null : _handleSave,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
