import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class RangoLogo extends StatelessWidget {
  const RangoLogo({super.key, this.compact = false, this.light = false});

  final bool compact;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final foreground = light ? RangoColors.ink : RangoColors.cream;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 38 : 50,
          height: compact ? 38 : 50,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [RangoColors.orange, RangoColors.gold],
            ),
            borderRadius: BorderRadius.circular(compact ? 11 : 15),
          ),
          child: Icon(
            Icons.lunch_dining_rounded,
            color: RangoColors.ink,
            size: compact ? 25 : 34,
          ),
        ),
        const SizedBox(width: 12),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: compact ? 'CADÊ MEU ' : 'CADÊ MEU\n'),
              const TextSpan(
                text: 'RANGO?',
                style: TextStyle(color: RangoColors.orange),
              ),
            ],
          ),
          style: TextStyle(
            color: foreground,
            fontFamily: 'sans-serif-condensed',
            fontSize: compact ? 17 : 25,
            height: .9,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            letterSpacing: -.8,
          ),
        ),
      ],
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    this.eyebrow,
    this.action,
  });

  final String title;
  final String? eyebrow;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) ...[
                  Text(
                    eyebrow!.toUpperCase(),
                    style: const TextStyle(
                      color: RangoColors.orange,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 5),
                ],
                Text(title, style: Theme.of(context).textTheme.headlineSmall),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ],
      );
}

class ClassroomAvatar extends StatelessWidget {
  const ClassroomAvatar({
    super.key,
    required this.classroom,
    this.size = 54,
    this.position,
  });

  final Map<String, dynamic> classroom;
  final double size;
  final int? position;

  @override
  Widget build(BuildContext context) {
    final code = classroom['code']?.toString();
    final path = classroomAsset(code);
    final color = classroomColor(classroom['color']?.toString());
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(size * .28),
            border: Border.all(color: Colors.white.withValues(alpha: .13)),
          ),
          clipBehavior: Clip.antiAlias,
          child: path == null
              ? Center(
                  child: Text(
                    code?.split('-').first ?? '?',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: size * .28,
                    ),
                  ),
                )
              : Image.asset(path, fit: BoxFit.cover),
        ),
        if (position != null)
          Positioned(
            right: -6,
            bottom: -6,
            child: Container(
              width: 25,
              height: 25,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: RangoColors.orange,
                shape: BoxShape.circle,
                border: Border.all(color: RangoColors.ink, width: 2),
              ),
              child: Text(
                '$position',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

String? classroomAsset(String? code) => const {
      '1A-ADM': 'assets/classrooms/1a-adm-wardens.jpg',
      '1A-DS': 'assets/classrooms/1a-ds-olympus.jpg',
      '1B-ADM': 'assets/classrooms/1b-adm-zenith.jpg',
      '1B-DS': 'assets/classrooms/1b-ds-ragnarok.jpg',
      '2A-ADM': 'assets/classrooms/2a-adm-spartta.jpg',
      '2A-DS': 'assets/classrooms/2a-ds-arcania.jpg',
      '2B-ADM': 'assets/classrooms/2b-adm-electra.jpg',
      '2B-DS': 'assets/classrooms/2b-ds-valhalla.jpg',
      '3A-ADM': 'assets/classrooms/3a-adm-midgard.jpg',
      '3A-DS': 'assets/classrooms/3a-ds-monarcas.jpg',
      '3B-ADM': 'assets/classrooms/3b-adm-atlantis.jpg',
      '3B-DS': 'assets/classrooms/3b-ds-ardharia.jpg',
    }[code];

Color classroomColor(String? value) {
  if (value == null) return RangoColors.raised;
  final hex = value.replaceFirst('#', '');
  if (hex.length != 6) return RangoColors.raised;
  final parsed = int.tryParse('FF$hex', radix: 16);
  return parsed == null ? RangoColors.raised : Color(parsed);
}

String friendlyName(String value) {
  if (value.isEmpty) return value;
  return value
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .map((word) => word.isEmpty
          ? word
          : '${word.substring(0, 1).toUpperCase()}${word.substring(1)}')
      .join(' ');
}
