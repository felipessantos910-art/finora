import 'dart:convert';

enum DashboardBlock {
  balance('Saldo', 'Saldo acumulado e evolução'),
  metrics('Receitas e despesas', 'Totais e comparação mensal'),
  performance('Desempenho', 'Resultado e quantidade de registros'),
  tools('Atalhos', 'Acesso às ferramentas'),
  candles('Trading View', 'Candles do saldo'),
  heatmap('Mapa de calor', 'Movimentações por dia'),
  categories('Categorias', 'Distribuição de despesas'),
  trends('Tendências', 'Receitas e despesas mensais'),
  goals('Metas', 'Progresso dos objetivos'),
  alerts('Alertas', 'Avisos locais'),
  recent('Transações recentes', 'Últimos registros do período');

  final String title;
  final String description;
  const DashboardBlock(this.title, this.description);
}

enum DashboardView { list, grid }

enum BlockWidth { full, half }

class DashboardItem {
  final DashboardBlock block;
  final bool visible;
  final BlockWidth width;
  const DashboardItem(
    this.block, {
    this.visible = true,
    this.width = BlockWidth.full,
  });

  DashboardItem copyWith({bool? visible, BlockWidth? width}) => DashboardItem(
    block,
    visible: visible ?? this.visible,
    width: width ?? this.width,
  );
}

class DashboardLayout {
  final DashboardView view;
  final bool compact;
  final List<DashboardItem> items;
  const DashboardLayout({
    required this.view,
    required this.compact,
    required this.items,
  });

  factory DashboardLayout.defaults({bool charts = true, bool recent = true}) =>
      DashboardLayout(
        view: DashboardView.grid,
        compact: false,
        items: [
          for (final b in DashboardBlock.values)
            DashboardItem(
              b,
              visible: b == DashboardBlock.goals || b == DashboardBlock.alerts
                  ? false
                  : b == DashboardBlock.recent
                  ? recent
                  : [
                      DashboardBlock.candles,
                      DashboardBlock.heatmap,
                      DashboardBlock.categories,
                      DashboardBlock.trends,
                    ].contains(b)
                  ? charts
                  : true,
            ),
        ],
      );

  factory DashboardLayout.decode(
    String? text, {
    bool charts = true,
    bool recent = true,
  }) {
    if (text == null || text.isEmpty) {
      return DashboardLayout.defaults(charts: charts, recent: recent);
    }
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      final seen = <DashboardBlock>{};
      final items = <DashboardItem>[];
      for (final value in json['items'] as List) {
        final row = value as Map<String, dynamic>;
        final block = DashboardBlock.values
            .where((b) => b.name == row['block'])
            .firstOrNull;
        if (block == null || !seen.add(block)) continue;
        items.add(
          DashboardItem(
            block,
            visible: row['visible'] == true,
            width: row['width'] == 'half' ? BlockWidth.half : BlockWidth.full,
          ),
        );
      }
      for (final block in DashboardBlock.values) {
        if (seen.add(block)) items.add(DashboardItem(block, visible: false));
      }
      return DashboardLayout(
        view: json['view'] == 'list' ? DashboardView.list : DashboardView.grid,
        compact: json['compact'] == true,
        items: items,
      );
    } catch (_) {
      return DashboardLayout.defaults(charts: charts, recent: recent);
    }
  }

  DashboardLayout copyWith({
    DashboardView? view,
    bool? compact,
    List<DashboardItem>? items,
  }) => DashboardLayout(
    view: view ?? this.view,
    compact: compact ?? this.compact,
    items: items ?? this.items,
  );

  String encode() => jsonEncode({
    'view': view.name,
    'compact': compact,
    'items': [
      for (final item in items)
        {
          'block': item.block.name,
          'visible': item.visible,
          'width': item.width.name,
        },
    ],
  });
}

abstract final class TagCodec {
  static const separator = '\u001f';
  static List<String> parse(String text) => [
    ...{
      for (final part in text.split(RegExp(r'[,;\n]')))
        if (part.trim().isNotEmpty)
          part.trim().toLowerCase().replaceAll(separator, ''),
    },
  ].take(20).where((s) => s.isNotEmpty && s.length <= 50).toList();

  static String? encode(Iterable<String> tags) {
    final values = tags.toList();
    return values.isEmpty
        ? null
        : '$separator${values.join(separator)}$separator';
  }

  static List<String> decode(String? value) => value == null
      ? const []
      : value.split(separator).where((s) => s.isNotEmpty).toList();
}

abstract final class AccentParser {
  static int? parse(String text) {
    final value = text.trim();
    final hex = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(value);
    if (hex != null) return 0xff000000 | int.parse(hex[1]!, radix: 16);
    final rgb = RegExp(
      r'^rgb\s*\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\)$',
      caseSensitive: false,
    ).firstMatch(value);
    if (rgb == null) return null;
    final parts = [for (var i = 1; i <= 3; i++) int.parse(rgb[i]!)];
    if (parts.any((n) => n > 255)) return null;
    return 0xff000000 | (parts[0] << 16) | (parts[1] << 8) | parts[2];
  }

  static String hex(int color) =>
      '#${(color & 0xffffff).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}
