/// plural(1, 'course') -> "1 course", plural(3, 'course') -> "3 courses"
String plural(int count, String word) => '$count $word${count == 1 ? '' : 's'}';
