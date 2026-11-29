/// Pure game engine for 2-player local Dots and Boxes.
class DotsAndBoxesGame {
  final int rows;
  final int cols;

  /// Horizontal edges: `[rows + 1][cols]`, 0 = empty, 1 = P1, 2 = P2.
  late List<List<int>> hEdges;

  /// Vertical edges: `[rows][cols + 1]`, 0 = empty, 1 = P1, 2 = P2.
  late List<List<int>> vEdges;

  /// Box owners: `[rows][cols]`, 0 = unclaimed, 1 = P1, 2 = P2.
  late List<List<int>> boxes;

  int current = 1;
  int p1Score = 0;
  int p2Score = 0;
  bool isOver = false;

  DotsAndBoxesGame({this.rows = 4, this.cols = 4}) {
    restart();
  }

  void restart() {
    hEdges = List.generate(rows + 1, (_) => List.filled(cols, 0));
    vEdges = List.generate(rows, (_) => List.filled(cols + 1, 0));
    boxes = List.generate(rows, (_) => List.filled(cols, 0));
    current = 1;
    p1Score = 0;
    p2Score = 0;
    isOver = false;
  }

  /// Winner player (`1` or `2`), or `0` for tie / not finished.
  int get winner {
    if (!isOver) return 0;
    if (p1Score > p2Score) return 1;
    if (p2Score > p1Score) return 2;
    return 0;
  }

  bool get isTie => isOver && p1Score == p2Score;

  bool _isBoxComplete(int r, int c) =>
      hEdges[r][c] != 0 &&
      hEdges[r + 1][c] != 0 &&
      vEdges[r][c] != 0 &&
      vEdges[r][c + 1] != 0;

  /// Claims an edge. Returns `true` if the move was valid.
  /// Completing >= 1 box keeps the turn with the current player.
  bool claimEdge({
    required bool horizontal,
    required int row,
    required int col,
  }) {
    if (isOver) return false;
    if (horizontal) {
      if (row < 0 || row > rows || col < 0 || col >= cols) return false;
      if (hEdges[row][col] != 0) return false;
      hEdges[row][col] = current;
    } else {
      if (row < 0 || row >= rows || col < 0 || col > cols) return false;
      if (vEdges[row][col] != 0) return false;
      vEdges[row][col] = current;
    }

    int completed = 0;
    final candidates = horizontal
        ? [(row - 1, col), (row, col)]
        : [(row, col - 1), (row, col)];

    for (final (br, bc) in candidates) {
      if (br >= 0 && br < rows && bc >= 0 && bc < cols) {
        if (boxes[br][bc] == 0 && _isBoxComplete(br, bc)) {
          boxes[br][bc] = current;
          completed++;
          if (current == 1) {
            p1Score++;
          } else {
            p2Score++;
          }
        }
      }
    }

    if (p1Score + p2Score == rows * cols) {
      isOver = true;
    } else if (completed == 0) {
      current = current == 1 ? 2 : 1;
    }
    return true;
  }
}
