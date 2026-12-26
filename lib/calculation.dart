import 'dart:math';

class Rate {
  final double value;
  final String date;
  final String source;
  final String url;
  const Rate(this.value, this.date, this.source, this.url);
}

double monthlyIncome(double amount, bool yearly) => yearly ? amount / 12 : amount;

double? convertIncome({required double amount, required bool yearly, required bool afterTax, required String from, required String to, Rate? rate}) {
  if (!afterTax || !amount.isFinite || amount <= 0) return null;
  final monthly = monthlyIncome(amount, yearly);
  if (from == to) return monthly;
  if (rate == null || !rate.value.isFinite || rate.value <= 0) return null;
  return monthly * rate.value;
}

double? priceRatio(double? fromIndex, double? toIndex) {
  if (fromIndex == null || toIndex == null || !fromIndex.isFinite || !toIndex.isFinite || fromIndex <= 0 || toIndex <= 0) return null;
  return toIndex / fromIndex * 100;
}

double? equivalisedAnnualIncome(double amount, bool yearly, bool afterTax, int adults, int children) {
  if (!afterTax || amount <= 0 || !amount.isFinite || adults < 1 || children < 0) return null;
  return (yearly ? amount : amount * 12) / sqrt(adults + children);
}

bool isRecentYear(int year, int nowYear, {int maxAge = 3}) => year <= nowYear && nowYear - year <= maxAge;
