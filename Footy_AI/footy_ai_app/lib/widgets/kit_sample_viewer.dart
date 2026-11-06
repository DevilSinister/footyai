import 'package:flutter/material.dart';

/// The player images of one detected kit, with an "Another player" button.
///
/// The server sends up to six images per kit, ranked best first. When the
/// first image happens to show a player of the other team (a crop around two
/// players, a referee), both kits would look like the same team; the user steps
/// through the kit's other players until the image clearly shows this kit.
class KitSampleViewer extends StatefulWidget {
  const KitSampleViewer({
    super.key,
    required this.imageUrls,
    required this.kitNumber,
  });

  final List<String> imageUrls;
  final int kitNumber;

  @override
  State<KitSampleViewer> createState() => _KitSampleViewerState();
}

class _KitSampleViewerState extends State<KitSampleViewer> {
  int _index = 0;

  @override
  void didUpdateWidget(KitSampleViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index >= widget.imageUrls.length) _index = 0;
  }

  void _next() {
    setState(() => _index = (_index + 1) % widget.imageUrls.length);
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.imageUrls;
    final count = urls.length;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFFE5E9E4)),
            if (count > 0)
              Semantics(
                image: true,
                label:
                    'Player wearing detected kit ${widget.kitNumber}, image ${_index + 1} of $count',
                child: Image.network(
                  urls[_index],
                  key: ValueKey(urls[_index]),
                  // The server sends a 16:9 view zoomed out around the player
                  // with their box drawn on. `cover` would crop that box away.
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : const Center(
                          child: SizedBox.square(
                            dimension: 28,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                        ),
                  errorBuilder: (_, _, _) => const Center(
                    child: Icon(Icons.person_outline, size: 44),
                  ),
                ),
              ),
            if (count > 1)
              Positioned(
                right: 10,
                bottom: 10,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xC710233F),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Text(
                          '${_index + 1} / $count',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Show another player wearing kit ${widget.kitNumber}',
                      child: FilledButton.icon(
                        key: ValueKey('another-player-${widget.kitNumber}'),
                        onPressed: _next,
                        icon: const Icon(Icons.refresh, size: 20),
                        label: const Text('Another player'),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF10233F),
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          elevation: 2,
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
