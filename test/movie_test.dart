import 'package:flutter_test/flutter_test.dart';
import 'package:global_cinema_hd/main.dart';

void main() {
  group('Movie', () {
    test('parses movie metadata and serializes favorites without losing fields', () {
      final movie = Movie.fromJson({
        'id': 42,
        'title': '测试电影',
        'overview': '剧情简介',
        'poster_path': '/poster.jpg',
        'backdrop_path': '/backdrop.jpg',
        'release_date': '2026-12-01',
        'vote_average': 8.4,
      });

      expect(movie.id, 42);
      expect(movie.title, '测试电影');
      expect(movie.rating, 8.4);
      expect(movie.posterUrl, 'https://image.tmdb.org/t/p/w500/poster.jpg');

      final restored = Movie.fromJson(movie.toJson());
      expect(restored.id, movie.id);
      expect(restored.title, movie.title);
      expect(restored.overview, movie.overview);
      expect(restored.posterPath, movie.posterPath);
      expect(restored.backdropPath, movie.backdropPath);
      expect(restored.releaseDate, movie.releaseDate);
      expect(restored.rating, movie.rating);
    });

    test('uses safe defaults for incomplete API responses', () {
      final movie = Movie.fromJson({'id': 7});
      expect(movie.title, '未命名影片');
      expect(movie.overview, isEmpty);
      expect(movie.rating, 0);
      expect(movie.posterUrl, isEmpty);
    });
  });
}
