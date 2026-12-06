import 'package:flutter/material.dart';
import '../../../../core/services/transfer_flyer_service.dart';
import '../../../../core/theme/app_colors.dart';

class GivingTransferFlyer extends StatefulWidget {
  const GivingTransferFlyer({super.key, required this.refreshSignal});
  final Object refreshSignal;
  @override
  State<GivingTransferFlyer> createState() => _GivingTransferFlyerState();
}

class _GivingTransferFlyerState extends State<GivingTransferFlyer> {
  late Future<String?> _future;
  @override
  void initState() {
    super.initState();
    _future = TransferFlyerService.loadMyUrl();
  }

  @override
  void didUpdateWidget(covariant GivingTransferFlyer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.refreshSignal, oldWidget.refreshSignal)) {
      _future = TransferFlyerService.loadMyUrl();
    }
  }

  void _open(String url) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FlyerViewer(url: url),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: _future,
    builder: (context, snapshot) {
      // Do not display stale data from the previous branch while reloading.
      if (snapshot.connectionState != ConnectionState.done) {
        return const SizedBox(
          height: 32,
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        );
      }
      if (snapshot.hasError) {
        return TextButton.icon(
          onPressed: () =>
              setState(() => _future = TransferFlyerService.loadMyUrl()),
          icon: const Icon(Icons.image_outlined),
          label: const Text('Could not load the branch flyer. Retry'),
        );
      }
      final url = snapshot.data;
      if (url == null) return const SizedBox.shrink();
      return Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Color(0xFFE4EDF2)),
        ),
        child: InkWell(
          onTap: () => _open(url),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Image.network(
                url,
                height: 280,
                width: double.infinity,
                fit: BoxFit.contain,
                semanticLabel: 'Your church branch giving flyer',
                errorBuilder: (_, _, _) => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'The branch flyer is currently unavailable.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.zoom_in_rounded,
                      size: 18,
                      color: AppColors.primaryBlue,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Tap flyer to enlarge',
                      style: TextStyle(
                        color: AppColors.primaryBlue,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _FlyerViewer extends StatelessWidget {
  const _FlyerViewer({required this.url});
  final String url;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      title: const Text(
        'Giving information',
        style: TextStyle(color: Colors.white),
      ),
      leading: IconButton(
        tooltip: 'Close flyer',
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.close),
      ),
    ),
    body: SafeArea(
      top: false,
      child: InteractiveViewer(
        minScale: 1,
        maxScale: 5,
        child: SizedBox.expand(
          child: Image.network(
            url,
            fit: BoxFit.contain,
            semanticLabel: 'Church giving flyer. Pinch to zoom.',
            errorBuilder: (_, _, _) => const Center(
              child: Text(
                'The flyer could not be opened. Close and reopen it to try again.',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
