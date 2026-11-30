/// Une una lista como se dice en español: "a", "a y b", "a, b y c".
String enumerarEnEspanol(List<String> partes) {
  if (partes.length < 2) return partes.join();
  return '${partes.sublist(0, partes.length - 1).join(', ')} y ${partes.last}';
}
