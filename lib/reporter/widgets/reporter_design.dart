import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/campus_reports.dart';

const reporterPrimary = Color(0xff4c5fc1);
const reporterSurface = Color(0xfff8f9ff);
const reporterInk = Color(0xff1b1b21);
const reporterMuted = Color(0xff686b78);
const reporterTint = Color(0xffe5e9ff);
const reporterOutline = Color(0xffdee1ed);
const reporterSuccess = Color(0xffdcefe2);
const reporterSuccessInk = Color(0xff236d46);

ThemeData reporterTheme() {
  final colors =
      ColorScheme.fromSeed(
        seedColor: reporterPrimary,
        surface: reporterSurface,
      ).copyWith(
        primary: reporterPrimary,
        onPrimary: Colors.white,
        primaryContainer: reporterTint,
        onPrimaryContainer: reporterPrimary,
        secondaryContainer: reporterTint,
        onSecondaryContainer: reporterPrimary,
        onSurface: reporterInk,
        onSurfaceVariant: reporterMuted,
        outlineVariant: reporterOutline,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: reporterSurface,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: reporterInk,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: reporterInk,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    ),
    chipTheme: const ChipThemeData(shape: StadiumBorder()),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      height: 74,
      indicatorColor: reporterTint,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 10,
          color: states.contains(WidgetState.selected)
              ? reporterPrimary
              : reporterMuted,
        ),
      ),
    ),
    dividerColor: reporterOutline,
  );
}

PreferredSizeWidget reporterHeader(
  String title,
  String subtitle, {
  VoidCallback? onBack,
  List<Widget>? actions,
}) => AppBar(
  toolbarHeight: 61,
  automaticallyImplyLeading: false,
  leading: onBack == null ? null : BackButton(onPressed: onBack),
  titleSpacing: onBack == null ? 18 : 0,
  title: Transform.translate(offset: const Offset(0, 3), child: Text(title)),
  actions: actions,
  bottom: PreferredSize(
    preferredSize: const Size.fromHeight(24),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 16, 5),
        child: Text(
          subtitle,
          style: const TextStyle(fontSize: 12, color: reporterMuted),
        ),
      ),
    ),
  ),
);

class ReporterCard extends StatelessWidget {
  const ReporterCard({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.onTap,
    this.padding = const EdgeInsets.all(15),
    this.radius = 17,
  });
  final Widget child;
  final Color color;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key, this.uppercase = true});
  final ReportStatus status;
  final bool uppercase;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = statusColors(status);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          uppercase ? status.label.toUpperCase() : status.label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: foreground,
          ),
        ),
      ),
    );
  }
}

(Color, Color) statusColors(ReportStatus status) => switch (status) {
  ReportStatus.pending => (const Color(0xfffff0d2), const Color(0xff966008)),
  ReportStatus.inProgress => (reporterTint, reporterPrimary),
  ReportStatus.invalid => (const Color(0xfffce3e0), const Color(0xffab3e36)),
  ReportStatus.resolved => (reporterSuccess, reporterSuccessInk),
};

String reportReference(String id) {
  final parts = id.split('-');
  if (int.tryParse(parts.last) case final index? when parts.first == 'demo') {
    return 'R-${(142 + index).toString().padLeft(4, '0')}';
  }
  final value = parts.first.toUpperCase();
  return 'R-${value.length > 8 ? value.substring(0, 8) : value}';
}

class ReportSuccessIcon extends StatelessWidget {
  const ReportSuccessIcon({super.key});

  @override
  Widget build(BuildContext context) => const CircleAvatar(
    radius: 66,
    backgroundColor: reporterSuccess,
    child: Icon(Icons.check_rounded, size: 62, color: reporterSuccessInk),
  );
}

const reporterTitle = TextStyle(
  color: reporterInk,
  fontSize: 20,
  fontWeight: FontWeight.w600,
);
const reporterCaption = TextStyle(color: reporterMuted, fontSize: 13);

class ReportPhotoStrip extends StatelessWidget {
  const ReportPhotoStrip({super.key, required this.photos, this.onRemove});
  final List<String> photos;
  final ValueChanged<int>? onRemove;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 96,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: photos.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final image = base64Decode(photos[index]);
        return Stack(
          children: [
            InkWell(
              onTap: () => showDialog<void>(
                context: context,
                builder: (context) => Dialog(
                  child: InteractiveViewer(
                    child: Image.memory(image, errorBuilder: _brokenPhoto),
                  ),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  image,
                  width: 100,
                  height: 96,
                  fit: BoxFit.cover,
                  errorBuilder: _brokenPhoto,
                ),
              ),
            ),
            if (onRemove != null)
              Positioned(
                right: 0,
                top: 0,
                child: IconButton.filledTonal(
                  tooltip: 'Remove photo ${index + 1}',
                  onPressed: () => onRemove!(index),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ),
          ],
        );
      },
    ),
  );

  static Widget _brokenPhoto(
    BuildContext context,
    Object error,
    StackTrace? trace,
  ) => const SizedBox(
    width: 100,
    height: 96,
    child: Icon(Icons.broken_image_outlined),
  );
}

class ReporterField extends StatelessWidget {
  const ReporterField(this.label, this.field, {super.key});
  final String label;
  final Widget field;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      Text(label, style: reporterCaption.copyWith(fontWeight: FontWeight.w600)),
      field,
    ],
  );
}
