import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

const portalNavy = Color(0xff0b2847);
const portalBlue = Color(0xff153b5b);
const portalTeal = Color(0xff006a66);
const portalSurface = Color(0xfff4f7fa);
const portalInk = Color(0xff0f2235);
const portalMuted = Color(0xff64748b);
const portalLine = Color(0xffe7eef5);
const portalGreen = Color(0xff059669);
const portalAmber = Color(0xffb45309);
const portalIndigo = Color(0xff4338ca);
const portalRose = Color(0xffe11d48);

TextStyle portalType(
  double size, {
  Color color = portalInk,
  FontWeight weight = FontWeight.w500,
  double spacing = 0,
  double height = 1.35,
  bool figures = false,
}) => TextStyle(
  fontFamily: 'Inter',
  fontSize: size,
  color: color,
  fontWeight: weight,
  fontVariations: [FontVariation('wght', weight.value.toDouble())],
  fontFeatures: figures ? const [FontFeature.tabularFigures()] : null,
  letterSpacing: spacing,
  height: height,
);

class PortalList extends StatelessWidget {
  const PortalList({
    super.key,
    required this.header,
    required this.children,
    this.controller,
    this.gap = 16,
    this.physics,
    this.fixedHeader = true,
    this.onRefresh,
  });
  final Widget header;
  final List<Widget> children;
  final ScrollController? controller;
  final double gap;
  final ScrollPhysics? physics;
  final bool fixedHeader;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final effectivePhysics =
        physics ??
        (onRefresh != null ? const AlwaysScrollableScrollPhysics() : null);

    Widget wrapRefresh(Widget list) {
      if (onRefresh == null) return list;
      return RefreshIndicator(
        onRefresh: onRefresh!,
        color: portalTeal,
        child: list,
      );
    }

    if (!fixedHeader) {
      return wrapRefresh(
        ListView(
          controller: controller,
          padding: EdgeInsets.only(bottom: bottomPad),
          physics: effectivePhysics,
          children: [
            header,
            for (var i = 0; i < children.length; i++)
              Padding(
                padding: EdgeInsets.fromLTRB(16, i == 0 ? 0 : gap, 16, 0),
                child: children[i],
              ),
            const PortalFooter(),
          ],
        ),
      );
    }
    return Column(
      children: [
        header,
        Expanded(
          child: wrapRefresh(
            ListView(
              controller: controller,
              padding: EdgeInsets.fromLTRB(0, 14, 0, bottomPad),
              physics: effectivePhysics,
              children: [
                for (var i = 0; i < children.length; i++)
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, i == 0 ? 0 : gap, 16, 0),
                    child: children[i],
                  ),
                const PortalFooter(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class PortalFooter extends StatelessWidget {
  const PortalFooter({super.key, this.login = false});
  final bool login;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: login ? 20 : 30, horizontal: 12),
    child: Center(
      heightFactor: 1,
      child: Container(
        padding: login
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 6)
            : EdgeInsets.zero,
        decoration: BoxDecoration(
          color: login ? const Color(0xffe8edf3) : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (login) ...[
              const Icon(Icons.code_rounded, size: 14, color: portalBlue),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                'Designed & Developed by IT team, TJB',
                textAlign: TextAlign.center,
                style: portalType(
                  login ? 11 : 12,
                  color: login ? portalBlue : const Color(0xffa6b4c5),
                  weight: FontWeight.w600,
                  spacing: .18,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class PortalCard extends StatelessWidget {
  const PortalCard({
    super.key,
    required this.child,
    this.tint = Colors.white,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
    this.border = portalLine,
    this.gradient,
    this.raised = false,
    this.minHeight = 0,
  });
  final Widget child;
  final Color tint, border;
  final EdgeInsetsGeometry padding;
  final double radius, minHeight;
  final Gradient? gradient;
  final bool raised;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    constraints: BoxConstraints(minHeight: minHeight),
    padding: padding,
    decoration: BoxDecoration(
      color: tint,
      gradient: gradient,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: border),
      boxShadow: [
        BoxShadow(
          color: Color(raised ? 0x18153b5b : 0x09153b5b),
          blurRadius: raised ? 24 : 9,
          offset: Offset(0, raised ? 8 : 3),
        ),
      ],
    ),
    child: child,
  );
}

class PortalPill extends StatelessWidget {
  const PortalPill(
    this.label, {
    super.key,
    this.color = portalTeal,
    this.background,
    this.icon,
    this.dot = false,
    this.outlined = false,
    this.size = 10.5,
  });
  final String label;
  final Color color;
  final Color? background;
  final IconData? icon;
  final bool dot, outlined;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: background ?? color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(24),
      border: outlined ? Border.all(color: color.withValues(alpha: .24)) : null,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot || icon != null) ...[
          if (dot)
            DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: const SizedBox.square(dimension: 6),
            )
          else
            Icon(icon, size: size + 3, color: color),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            label,
            style: portalType(size, color: color, weight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class PortalHeading extends StatelessWidget {
  const PortalHeading(
    this.title, {
    super.key,
    this.icon,
    this.trailing,
    this.subtitle,
    this.uppercase = false,
    this.color = portalInk,
  });
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final bool uppercase;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (icon != null) ...[
        Icon(icon, color: portalTeal, size: 16),
        const SizedBox(width: 6),
      ],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              uppercase ? title.toUpperCase() : title,
              style: portalType(
                uppercase ? 12 : 14,
                weight: FontWeight.w700,
                color: color,
                spacing: uppercase ? .6 : -.25,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!, style: portalType(11, color: portalMuted)),
            ],
          ],
        ),
      ),
      if (trailing != null) ...[
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * .38,
          ),
          child: trailing!,
        ),
      ],
    ],
  );
}

class PortalIcon extends StatelessWidget {
  const PortalIcon(
    this.icon, {
    super.key,
    this.color = portalBlue,
    this.fill,
    this.size = 34,
    this.iconSize = 18,
    this.radius = 9,
  });
  final IconData icon;
  final Color color;
  final Color? fill;
  final double size, iconSize, radius;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: fill ?? color.withValues(alpha: .09),
      borderRadius: BorderRadius.circular(radius),
    ),
    child: Icon(icon, size: iconSize, color: color),
  );
}

class PortalAction extends StatelessWidget {
  const PortalAction(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.trailing,
    this.fill = const Color(0xfff3f7fc),
    this.color = portalBlue,
    this.border,
    this.gradient,
    this.height = 42,
    this.radius = 12,
    this.fontSize = 12,
    this.bold = false,
    this.loading = false,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon, trailing;
  final Color fill, color;
  final Color? border;
  final Gradient? gradient;
  final double height, radius, fontSize;
  final bool bold, loading;
  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: border == null ? BorderSide.none : BorderSide(color: border!),
    );
    return Semantics(
      button: true,
      enabled: onTap != null && !loading,
      child: Opacity(
        opacity: onTap == null ? .55 : 1,
        child: Material(
          color: fill,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(gradient: gradient),
            child: InkWell(
              onTap: loading ? null : onTap,
              child: Container(
                constraints: BoxConstraints(minHeight: height),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                alignment: Alignment.center,
                child: loading
                    ? SizedBox.square(
                        dimension: 17,
                        child: CircularProgressIndicator(
                          color: color,
                          strokeWidth: 2,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null) ...[
                            Icon(icon, color: color, size: fontSize + 4),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: portalType(
                                fontSize,
                                color: color,
                                weight: bold
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                          if (trailing != null) ...[
                            const SizedBox(width: 7),
                            Icon(trailing, color: color, size: fontSize + 4),
                          ],
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const portalGradient = LinearGradient(
  colors: [Color(0xff071f35), Color(0xff103454), portalTeal],
);

class PortalPunch extends StatelessWidget {
  const PortalPunch({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.beforeCheckIn = false,
  });
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback? onPressed;
  final bool loading, beforeCheckIn;

  @override
  Widget build(BuildContext context) {
    final outer = beforeCheckIn ? 174.0 : 168.0;
    final amber = color == portalAmber;
    final indigo = color == portalIndigo;
    final light = amber
        ? const Color(0xffffc44d)
        : indigo
        ? const Color(0xffa5b4fc)
        : const Color(0xff99f6e4);
    final inner = beforeCheckIn
        ? const [Color(0xff00736e), Color(0xff15466d), Color(0xff0b2847)]
        : amber
        ? const [Color(0xffb45309), Color(0xff78350f)]
        : indigo
        ? const [Color(0xff4338ca), Color(0xff272264)]
        : const [Color(0xff116863), Color(0xff043a39)];
    return SizedBox.square(
      dimension: outer,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (final (size, fill) in [
            (
              outer,
              beforeCheckIn
                  ? portalTeal.withValues(alpha: .07)
                  : light.withValues(alpha: .17),
            ),
            (
              144.0,
              beforeCheckIn
                  ? portalTeal.withValues(alpha: .12)
                  : light.withValues(alpha: .20),
            ),
            (120.0, beforeCheckIn ? Colors.transparent : light),
          ])
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
            ),
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: inner,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: .23),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: loading ? null : onPressed,
                child: Center(
                  child: loading
                      ? const CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              icon,
                              size: beforeCheckIn ? 42 : 36,
                              color: amber
                                  ? const Color(0xfffde68a)
                                  : indigo
                                  ? const Color(0xffc7d2fe)
                                  : const Color(0xff99ece6),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              label,
                              style: portalType(
                                beforeCheckIn ? 10 : 11,
                                color: Colors.white,
                                weight: FontWeight.w800,
                                spacing: .2,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PortalNav extends StatelessWidget {
  const PortalNav({
    super.key,
    required this.selected,
    this.accent = portalTeal,
    this.punchIcon = Icons.fingerprint_rounded,
    this.onPunch,
  });
  final String selected;
  final Color accent;
  final IconData punchIcon;
  final VoidCallback? onPunch;

  @override
  Widget build(BuildContext context) {
    final textHeight = MediaQuery.textScalerOf(context).scale(10) * 1.35;
    void navigate(String path) {
      if (path != selected) context.go(path);
    }

    Widget item(String path, String label, IconData icon) {
      final center = path == '/home';
      final active =
          path == selected ||
          center &&
              (selected == '/tea-break' || selected == '/active-office-work');
      final color = active ? accent : const Color(0xff8898ae);
      return Expanded(
        child: Semantics(
          selected: active,
          button: true,
          child: InkWell(
            onTap: center
                ? onPunch ?? () => navigate(path)
                : () => navigate(path),
            child: Align(
              alignment: center ? Alignment.topCenter : Alignment.bottomCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (center)
                    Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                        gradient: LinearGradient(
                          begin: Alignment.bottomLeft,
                          end: Alignment.topRight,
                          colors: [
                            accent == portalAmber
                                ? const Color(0xff78350f)
                                : accent == portalIndigo
                                ? const Color(0xff211a50)
                                : portalNavy,
                            accent == portalAmber
                                ? const Color(0xfff59e0b)
                                : accent,
                          ],
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x24153b5b),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(icon, size: 27, color: Colors.white),
                    )
                  else ...[
                    Icon(icon, color: color, size: 22),
                    const SizedBox(height: 7),
                  ],
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: portalType(
                      10,
                      color: center && !active ? portalNavy : color,
                      weight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  SizedBox.square(
                    dimension: 5,
                    child: active
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: color,
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            top: 18,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(top: BorderSide(color: portalLine)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x100f2940),
                    blurRadius: 18,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(left: 6, right: 6, bottom: 5),
            child: SizedBox(
              height: 89.0 + (textHeight - 13.5).clamp(0.0, double.infinity),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  item(
                    '/calendar',
                    'Attendance',
                    Icons.calendar_today_outlined,
                  ),
                  item(
                    '/leave-requests',
                    'Leave',
                    Icons.event_available_outlined,
                  ),
                  item('/home', 'Punch', punchIcon),
                  item('/reports', 'Report', Icons.bar_chart_rounded),
                  item('/profile', 'Profile', Icons.person_outline_rounded),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
