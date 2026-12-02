import 'package:flutter/material.dart';
import '../../theme/omni_theme_extensions.dart';
import '../../tokens/omni_breakpoints.dart';
import '../../tokens/omni_colors.dart';

/// Pantalla de lista con título grande al estilo iOS: arriba el título va
/// grande y, al hacer scroll, se encoge hasta la barra (que queda fija con una
/// línea fina debajo).
///
/// El [body] es el contenido habitual de la pantalla (listas, estados vacíos,
/// `RefreshIndicator`…): su lista se coordina sola con el título porque usa el
/// controlador de scroll principal. No pases un `controller` propio a esa lista.
///
/// Úsalo en pantallas de consulta (clientes, historial, sucursales…). En las
/// operativas (POS) y formularios se mantiene el `AppBar` compacto.
class OmniLargeTitleScaffold extends StatelessWidget {
  const OmniLargeTitleScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.floatingActionButton,
    this.maxWidth = OmniBreakpoints.desktop,
  });

  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;

  /// Ancho de la columna centrada: el mismo que usa el contenido de la
  /// pantalla, para que título y contenido arranquen en la misma línea.
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final bar = theme.appBarTheme;
    return Scaffold(
      floatingActionButton: floatingActionButton,
      // El título, la flecha de volver y el contenido comparten la misma
      // columna centrada (la de OmniResponsiveCenter): en pantallas anchas el
      // título no queda pegado al borde mientras la lista va centrada.
      body: OmniResponsiveCenter(
        maxWidth: maxWidth,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            // Título expandido a 34 pt negrita (`displayLg`), la medida del
            // título grande de iOS. El AppBarTheme global fija `titleTextStyle`,
            // que Flutter usaría también para el título expandido; aquí se
            // reconstruye sin él para que el expandido tome `headlineMedium` y
            // el compacto el `titleLarge` de siempre.
            Theme(
              data: theme.copyWith(
                textTheme: theme.textTheme.copyWith(
                  headlineMedium: context.text.displayLg,
                ),
                appBarTheme: AppBarTheme(
                  backgroundColor: bar.backgroundColor,
                  foregroundColor: bar.foregroundColor,
                  surfaceTintColor: bar.surfaceTintColor,
                  elevation: bar.elevation,
                  scrolledUnderElevation: bar.scrolledUnderElevation,
                  centerTitle: bar.centerTitle,
                  titleSpacing: bar.titleSpacing,
                  iconTheme: bar.iconTheme,
                  actionsIconTheme: bar.actionsIconTheme,
                  toolbarTextStyle: bar.toolbarTextStyle,
                  systemOverlayStyle: bar.systemOverlayStyle,
                ),
              ),
              child: SliverAppBar.large(
                title: Text(title),
                actions: actions,
                pinned: true,
                backgroundColor: c.bg,
                surfaceTintColor: OmniPalette.transparent,
                scrolledUnderElevation: 0,
                forceElevated: innerBoxIsScrolled,
                shape: innerBoxIsScrolled
                    ? Border(bottom: BorderSide(color: c.borderSubtle))
                    : null,
              ),
            ),
          ],
          body: body,
        ),
      ),
    );
  }
}
