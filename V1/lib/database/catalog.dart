import '../domain/finance.dart';

class CategorySeed {
  final String name;
  final EntryKind kind;
  final String icon;
  final int color;
  const CategorySeed(this.name, this.kind, this.icon, this.color);
}

const categorySeeds = <CategorySeed>[
  CategorySeed('Salário', EntryKind.income, 'work', 0),
  CategorySeed('Freelance', EntryKind.income, 'computer', 1),
  CategorySeed('Investimentos', EntryKind.income, 'trend', 2),
  CategorySeed('Presentes', EntryKind.income, 'gift', 3),
  CategorySeed('Rendimentos', EntryKind.income, 'diamond', 4),
  CategorySeed('Outros', EntryKind.income, 'more', 5),
  CategorySeed('Alimentação', EntryKind.expense, 'food', 3),
  CategorySeed('Transporte', EntryKind.expense, 'car', 1),
  CategorySeed('Moradia', EntryKind.expense, 'home', 4),
  CategorySeed('Assinaturas', EntryKind.expense, 'repeat', 2),
  CategorySeed('Lazer', EntryKind.expense, 'movie', 5),
  CategorySeed('Saúde', EntryKind.expense, 'health', 0),
  CategorySeed('Compras', EntryKind.expense, 'bag', 1),
  CategorySeed('Educação', EntryKind.expense, 'school', 2),
  CategorySeed('Academia', EntryKind.expense, 'fitness', 4),
  CategorySeed('Outros', EntryKind.expense, 'more', 5),
];
