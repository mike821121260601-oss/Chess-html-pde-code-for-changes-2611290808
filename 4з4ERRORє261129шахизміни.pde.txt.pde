            /* =====================================================================
   TeraChess IA  —  шаховий рушій мовою Processing (Java)
   Для APDE 0.5.3 (Android) та комп'ютерного Processing.
   Один файл. Двигун і інтерфейс — звичайний код, усе видно й можна міняти.
   Особливості: комп'ютер проти комп'ютера на обраній глибині;
   «думки» рушія для всіх ходів (на екрані та в консолі);
   показ реально досягнутої глибини у дереві (продовження за взяттями/шахами);
   примітка про ендшпіль, коли мало фігур. Глибина рахується у півходах.
   ===================================================================== */

/* ============================ ДВИГУН ============================ */
class Move {
  int from, to;
  char piece, captured, promotion, flag; // flag: 0 нічого, 'k' рок-коротка, 'q' рок-довга, 'e' еп, 'd' подвійний
  int ord;
  Move(int f, int t, char pc, char cap, char pr, char fl) { from=f; to=t; piece=pc; captured=cap; promotion=pr; flag=fl; }
}
class Undo { Move move; char captured; String castling; int ep, half, full; char epCaptured; int epCapturedIdx; }
class ScoredMove { Move move; int score; ScoredMove(Move m, int s) { move=m; score=s; } }
class SearchResult { Move move; int score, depth, seldepth, nodes, timeMs; ArrayList<ScoredMove> rootScores = new ArrayList<ScoredMove>(); }

class Engine {
  char[] b = new char[64];
  char turn = 'w';
  String castling = "KQkq";
  int ep = -1, half = 0, full = 1;
  int nodes = 0, maxPly = 0;
  long deadline = 0;

  static final int[] VALUE = new int[128];
  static final int[] PST_P = new int[64], PST_N = new int[64], PST_B = new int[64];
  static final int[] PST_R = new int[64], PST_Q = new int[64], PST_K = new int[64], PST_KE = new int[64];
  static final int MATE = 100000;
  static final String TIMEOUT = "TIMEOUT";
  static final int[][] KN = {{-2,-1},{-2,1},{-1,-2},{-1,2},{1,-2},{1,2},{2,-1},{2,1}};
  static final int[][] KG = {{-1,-1},{-1,0},{-1,1},{0,-1},{0,1},{1,-1},{1,0},{1,1}};
  static final int[][] RD = {{-1,0},{1,0},{0,-1},{0,1}};
  static final int[][] BD = {{-1,-1},{-1,1},{1,-1},{1,1}};
  static final int[][] QD = {{-1,-1},{-1,1},{1,-1},{1,1},{-1,0},{1,0},{0,-1},{0,1}};

  static {
    VALUE['P']=100; VALUE['N']=320; VALUE['B']=330; VALUE['R']=500; VALUE['Q']=900; VALUE['K']=20000;
    int[] p = {0,0,0,0,0,0,0,0, 50,50,50,50,50,50,50,50, 10,10,20,30,30,20,10,10, 5,5,10,25,25,10,5,5,
      0,0,0,20,20,0,0,0, 5,-5,-10,0,0,-10,-5,5, 5,10,10,-20,-20,10,10,5, 0,0,0,0,0,0,0,0};
    int[] n = {-50,-40,-30,-30,-30,-30,-40,-50, -40,-20,0,0,0,0,-20,-40, -30,0,10,15,15,10,0,-30,
      -30,5,15,20,20,15,5,-30, -30,0,15,20,20,15,0,-30, -30,5,10,15,15,10,5,-30,
      -40,-20,0,5,5,0,-20,-40, -50,-40,-30,-30,-30,-30,-40,-50};
    int[] bi = {-20,-10,-10,-10,-10,-10,-10,-20, -10,0,0,0,0,0,0,-10, -10,0,5,10,10,5,0,-10,
      -10,5,5,10,10,5,5,-10, -10,0,10,10,10,10,0,-10, -10,10,10,10,10,10,10,-10,
      -10,5,0,0,0,0,5,-10, -20,-10,-10,-10,-10,-10,-10,-20};
    int[] r = {0,0,0,0,0,0,0,0, 5,10,10,10,10,10,10,5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5,
      -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, 0,0,0,5,5,0,0,0};
    int[] q = {-20,-10,-10,-5,-5,-10,-10,-20, -10,0,0,0,0,0,0,-10, -10,0,5,5,5,5,0,-10,
      -5,0,5,5,5,5,0,-5, 0,0,5,5,5,5,0,-5, -10,5,5,5,5,5,0,-10, -10,0,5,0,0,0,0,-10,
      -20,-10,-10,-5,-5,-10,-10,-20};
    int[] k = {-30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30,
      -30,-40,-40,-50,-50,-40,-40,-30, -20,-30,-30,-40,-40,-30,-30,-20, -10,-20,-20,-20,-20,-20,-20,-10,
      20,20,0,0,0,0,20,20, 20,30,10,0,0,10,30,20};
    int[] ke = {-50,-40,-30,-20,-20,-30,-40,-50, -30,-20,-10,0,0,-10,-20,-30, -30,-10,20,30,30,20,-10,-30,
      -30,-10,30,40,40,30,-10,-30, -30,-10,30,40,40,30,-10,-30, -30,-10,20,30,30,20,-10,-30,
      -30,-30,0,0,0,0,-30,-30, -50,-30,-30,-30,-30,-30,-30,-50};
    System.arraycopy(p,0,PST_P,0,64); System.arraycopy(n,0,PST_N,0,64); System.arraycopy(bi,0,PST_B,0,64);
    System.arraycopy(r,0,PST_R,0,64); System.arraycopy(q,0,PST_Q,0,64); System.arraycopy(k,0,PST_K,0,64);
    System.arraycopy(ke,0,PST_KE,0,64);
  }

  static final String START_FEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";

  static char colorOf(char p) { if (p == 0) return 0; return Character.isUpperCase(p) ? 'w' : 'b'; }
  static char opposite(char c) { return c == 'w' ? 'b' : 'w'; }
  boolean onBoard(int r, int c) { return r >= 0 && r < 8 && c >= 0 && c < 8; }
  static String sqToAlg(int i) { return "" + (char)('a' + (i & 7)) + (8 - (i >> 3)); }
  static int algToSq(String s) { return (8 - (s.charAt(1) - '0')) * 8 + (s.charAt(0) - 'a'); }

  void parseFen(String fen) {
    for (int i = 0; i < 64; i++) b[i] = 0;
    String[] parts = fen.trim().split("\\s+");
    String[] rows = parts[0].split("/");
    for (int r = 0; r < 8; r++) { int c = 0;
      for (int k = 0; k < rows[r].length(); k++) { char ch = rows[r].charAt(k);
        if (ch >= '1' && ch <= '8') c += (ch - '0'); else { b[r * 8 + c] = ch; c++; } } }
    turn = parts[1].charAt(0);
    castling = parts[2];
    ep = parts[3].equals("-") ? -1 : algToSq(parts[3]);
    half = parts.length > 4 ? Integer.parseInt(parts[4]) : 0;
    full = parts.length > 5 ? Integer.parseInt(parts[5]) : 1;
  }

  static String removeCastling(String cr, char ch) {
    if (cr == null || cr.equals("-")) return "-";
    StringBuilder sb = new StringBuilder();
    for (int i = 0; i < cr.length(); i++) if (cr.charAt(i) != ch) sb.append(cr.charAt(i));
    return sb.length() == 0 ? "-" : sb.toString();
  }

  boolean attacked(int idx, char by) {
    int r = idx >> 3, c = idx & 7;
    int pr = r + (by == 'w' ? 1 : -1);
    for (int dc = -1; dc <= 1; dc += 2) { int nc = c + dc;
      if (onBoard(pr, nc)) { char p = b[pr*8+nc]; if (p != 0 && colorOf(p) == by && Character.toUpperCase(p) == 'P') return true; } }
    for (int[] d : KN) { int nr=r+d[0], nc=c+d[1]; if (onBoard(nr,nc)) { char p=b[nr*8+nc]; if (p!=0 && colorOf(p)==by && Character.toUpperCase(p)=='N') return true; } }
    for (int[] d : KG) { int nr=r+d[0], nc=c+d[1]; if (onBoard(nr,nc)) { char p=b[nr*8+nc]; if (p!=0 && colorOf(p)==by && Character.toUpperCase(p)=='K') return true; } }
    for (int[] d : RD) { int nr=r+d[0], nc=c+d[1]; while (onBoard(nr,nc)) { char p=b[nr*8+nc]; if (p!=0) { if (colorOf(p)==by){char u=Character.toUpperCase(p); if(u=='R'||u=='Q') return true;} break; } nr+=d[0]; nc+=d[1]; } }
    for (int[] d : BD) { int nr=r+d[0], nc=c+d[1]; while (onBoard(nr,nc)) { char p=b[nr*8+nc]; if (p!=0) { if (colorOf(p)==by){char u=Character.toUpperCase(p); if(u=='B'||u=='Q') return true;} break; } nr+=d[0]; nc+=d[1]; } }
    return false;
  }
  int kingSquare(char color) { char t = color == 'w' ? 'K' : 'k'; for (int i = 0; i < 64; i++) if (b[i] == t) return i; return -1; }
  boolean inCheck(char color) { int k = kingSquare(color); return k >= 0 && attacked(k, opposite(color)); }

  void addPawn(ArrayList<Move> ms, int from, int to, char color, boolean promo, char flag, char cap) {
    char pc = color == 'w' ? 'P' : 'p';
    if (promo) { ms.add(new Move(from,to,pc,cap,'Q',flag)); ms.add(new Move(from,to,pc,cap,'R',flag)); ms.add(new Move(from,to,pc,cap,'B',flag)); ms.add(new Move(from,to,pc,cap,'N',flag)); }
    else ms.add(new Move(from,to,pc,cap,(char)0,flag));
  }

  ArrayList<Move> genPseudo(char color) {
    ArrayList<Move> ms = new ArrayList<Move>();
    for (int idx = 0; idx < 64; idx++) {
      char p = b[idx]; if (p == 0 || colorOf(p) != color) continue;
      int r = idx >> 3, c = idx & 7, up = color == 'w' ? -1 : 1;
      char type = Character.toUpperCase(p);
      if (type == 'P') {
        int startRow = color == 'w' ? 6 : 1, promoRow = color == 'w' ? 0 : 7, nr = r + up;
        if (onBoard(nr,c) && b[nr*8+c] == 0) {
          addPawn(ms, idx, nr*8+c, color, nr == promoRow, (char)0, (char)0);
          if (r == startRow) { int nr2 = r + 2*up; if (b[nr2*8+c] == 0) ms.add(new Move(idx, nr2*8+c, p, (char)0, (char)0, 'd')); } }
        for (int dc = -1; dc <= 1; dc += 2) { int nc = c + dc; if (!onBoard(nr,nc)) continue; char t = b[nr*8+nc];
          if (t != 0 && colorOf(t) != color) addPawn(ms, idx, nr*8+nc, color, nr == promoRow, (char)0, t);
          else if (t == 0 && nr*8+nc == ep) ms.add(new Move(idx, nr*8+nc, p, color=='w'?'p':'P', (char)0, 'e')); }
      } else if (type == 'N' || type == 'K') {
        int[][] ds = type == 'N' ? KN : KG;
        for (int[] d : ds) { int nr=r+d[0], nc=c+d[1]; if (!onBoard(nr,nc)) continue; char t=b[nr*8+nc]; if (t==0 || colorOf(t)!=color) ms.add(new Move(idx, nr*8+nc, p, t, (char)0, (char)0)); }
        if (type == 'K') addCastling(ms, color, idx);
      } else {
        int[][] ds = type == 'R' ? RD : (type == 'B' ? BD : QD);
        for (int[] d : ds) { int nr=r+d[0], nc=c+d[1]; while (onBoard(nr,nc)) { char t=b[nr*8+nc]; if (t==0) ms.add(new Move(idx,nr*8+nc,p,(char)0,(char)0,(char)0)); else { if (colorOf(t)!=color) ms.add(new Move(idx,nr*8+nc,p,t,(char)0,(char)0)); break; } nr+=d[0]; nc+=d[1]; } }
      }
    }
    return ms;
  }

  void addCastling(ArrayList<Move> ms, char color, int kingIdx) {
    if (inCheck(color)) return;
    char opp = opposite(color);
    if (color == 'w') { if (kingIdx != 60) return;
      if (castling.indexOf('K')>=0 && b[61]==0 && b[62]==0 && !attacked(61,opp) && !attacked(62,opp)) ms.add(new Move(60,62,'K',(char)0,(char)0,'k'));
      if (castling.indexOf('Q')>=0 && b[59]==0 && b[58]==0 && b[57]==0 && !attacked(59,opp) && !attacked(58,opp)) ms.add(new Move(60,58,'K',(char)0,(char)0,'q'));
    } else { if (kingIdx != 4) return;
      if (castling.indexOf('k')>=0 && b[5]==0 && b[6]==0 && !attacked(5,opp) && !attacked(6,opp)) ms.add(new Move(4,6,'k',(char)0,(char)0,'k'));
      if (castling.indexOf('q')>=0 && b[3]==0 && b[2]==0 && b[1]==0 && !attacked(3,opp) && !attacked(2,opp)) ms.add(new Move(4,2,'k',(char)0,(char)0,'q')); }
  }

  Undo makeMove(Move m) {
    Undo u = new Undo();
    u.move=m; u.captured=b[m.to]; u.castling=castling; u.ep=ep; u.half=half; u.full=full;
    char color = colorOf(m.piece), type = Character.toUpperCase(m.piece);
    b[m.to]=m.piece; b[m.from]=0;
    if (m.flag=='e') { int ci = color=='w' ? m.to+8 : m.to-8; u.epCaptured=b[ci]; u.epCapturedIdx=ci; b[ci]=0; }
    if (m.promotion != 0) b[m.to] = color=='w' ? m.promotion : Character.toLowerCase(m.promotion);
    if (m.flag=='k') { if (color=='w'){ b[61]=b[63]; b[63]=0; } else { b[5]=b[7]; b[7]=0; } }
    else if (m.flag=='q') { if (color=='w'){ b[59]=b[56]; b[56]=0; } else { b[3]=b[0]; b[0]=0; } }
    String cr = castling;
    if (type=='K') { cr = removeCastling(cr, color=='w'?'K':'k'); cr = removeCastling(cr, color=='w'?'Q':'q'); }
    if (type=='R') { if (m.from==63) cr=removeCastling(cr,'K'); if (m.from==56) cr=removeCastling(cr,'Q'); if (m.from==7) cr=removeCastling(cr,'k'); if (m.from==0) cr=removeCastling(cr,'q'); }
    if (m.captured!=0 && Character.toUpperCase(m.captured)=='R') { if (m.to==63) cr=removeCastling(cr,'K'); if (m.to==56) cr=removeCastling(cr,'Q'); if (m.to==7) cr=removeCastling(cr,'k'); if (m.to==0) cr=removeCastling(cr,'q'); }
    castling = cr;
    if (type=='P' && Math.abs((m.to>>3)-(m.from>>3))==2) ep = color=='w' ? m.from-8 : m.from+8; else ep = -1;
    half = (type=='P' || m.captured!=0) ? 0 : half+1;
    if (color=='b') full++;
    turn = opposite(color);
    return u;
  }

  void unmakeMove(Undo u) {
    Move m = u.move;
    b[m.from] = m.piece;
    if (m.flag=='e') { b[m.to]=0; b[u.epCapturedIdx]=u.epCaptured; } else b[m.to]=u.captured;
    if (m.flag=='k' || m.flag=='q') { char color = colorOf(m.piece);
      if (color=='w'){ if (m.flag=='k'){ b[63]=b[61]; b[61]=0; } else { b[56]=b[59]; b[59]=0; } }
      else { if (m.flag=='k'){ b[7]=b[5]; b[5]=0; } else { b[0]=b[3]; b[3]=0; } } }
    castling=u.castling; ep=u.ep; half=u.half; full=u.full;
    turn = colorOf(m.piece);
  }

  ArrayList<Move> genLegal(char color) {
    ArrayList<Move> out = new ArrayList<Move>();
    for (Move m : genPseudo(color)) { Undo u = makeMove(m); if (!inCheck(color)) out.add(m); unmakeMove(u); }
    return out;
  }

  int evaluate() {
    int score = 0, majors = 0;
    for (int i = 0; i < 64; i++) { char p=b[i]; if (p==0) continue; char t=Character.toUpperCase(p); if (t!='P' && t!='K') majors++; }
    boolean endgame = majors <= 4;
    for (int i = 0; i < 64; i++) { char p=b[i]; if (p==0) continue;
      char t=Character.toUpperCase(p); boolean white=Character.isUpperCase(p);
      int[] tab = t=='K' ? (endgame?PST_KE:PST_K) : t=='P'?PST_P : t=='N'?PST_N : t=='B'?PST_B : t=='R'?PST_R : PST_Q;
      int v = VALUE[t] + tab[white?i:63-i]; score += white ? v : -v; }
    return turn == 'w' ? score : -score;
  }

  void checkTime() { if ((nodes & 2047) == 0 && System.currentTimeMillis() > deadline) throw new RuntimeException(TIMEOUT); }

  void orderMoves(ArrayList<Move> ms) {
    for (Move m : ms) { int s=0; if (m.captured!=0) s += VALUE[Character.toUpperCase(m.captured)]*10 - VALUE[Character.toUpperCase(m.piece)]; if (m.promotion!=0) s += VALUE[Character.toUpperCase(m.promotion)]; m.ord=s; }
    Collections.sort(ms, new Comparator<Move>() { public int compare(Move a, Move c) { return c.ord - a.ord; } });
  }

  int quiesce(int alpha, int beta, int ply) {
    if (ply > maxPly) maxPly = ply; nodes++; checkTime();
    int stand = evaluate();
    if (stand >= beta) return beta;
    if (stand > alpha) alpha = stand;
    ArrayList<Move> caps = new ArrayList<Move>();
    for (Move m : genLegal(turn)) if (m.captured != 0 || m.promotion != 0) caps.add(m);
    orderMoves(caps);
    for (Move m : caps) { Undo u = makeMove(m); int sc; try { sc = -quiesce(-beta, -alpha, ply+1); } finally { unmakeMove(u); }
      if (sc >= beta) return beta; if (sc > alpha) alpha = sc; }
    return alpha;
  }

  int negamax(int depth, int alpha, int beta, int ply) {
    if (ply > maxPly) maxPly = ply; nodes++; checkTime();
    if (depth <= 0) return quiesce(alpha, beta, ply);
    ArrayList<Move> ms = genLegal(turn);
    if (ms.isEmpty()) return inCheck(turn) ? -MATE + ply : 0;
    orderMoves(ms);
    for (Move m : ms) { Undo u = makeMove(m); int sc; try { sc = -negamax(depth-1, -beta, -alpha, ply+1); } finally { unmakeMove(u); }
      if (sc >= beta) return beta; if (sc > alpha) alpha = sc; }
    return alpha;
  }

  SearchResult findBestMove(int maxDepth, int budgetMs) {
    long start = System.currentTimeMillis();
    nodes = 0; maxPly = 0; deadline = start + budgetMs;
    ArrayList<Move> legal = genLegal(turn);
    if (legal.isEmpty()) return null;
    SearchResult res = new SearchResult();
    Move best = legal.get(0); int bestScore = 0, reached = 0;
    ArrayList<ScoredMove> rootScores = new ArrayList<ScoredMove>();
    for (int d = 1; d <= maxDepth; d++) {
      Move bestThis = null; int scoreThis = -1000000;
      ArrayList<ScoredMove> scores = new ArrayList<ScoredMove>();
      ArrayList<Move> ordered = new ArrayList<Move>();
      ordered.add(best);
      ArrayList<Move> rest = new ArrayList<Move>();
      for (Move m : legal) if (m != best) rest.add(m);
      orderMoves(rest); ordered.addAll(rest);
      boolean aborted = false;
      try {
        for (Move m : ordered) { Undo u = makeMove(m); int sc; try { sc = -negamax(d-1, -1000000, 1000000, 1); } finally { unmakeMove(u); }
          scores.add(new ScoredMove(m, sc)); if (sc > scoreThis) { scoreThis = sc; bestThis = m; } }
      } catch (RuntimeException e) { if (TIMEOUT.equals(e.getMessage())) aborted = true; else throw e; }
      if (aborted) break;
      best = bestThis; bestScore = scoreThis; reached = d; rootScores = scores;
      if (Math.abs(bestScore) > MATE - 1000) break;
      if (System.currentTimeMillis() >= deadline) break;
    }
    Collections.sort(rootScores, new Comparator<ScoredMove>() { public int compare(ScoredMove a, ScoredMove c) { return c.score - a.score; } });
    res.move=best; res.score=bestScore; res.depth=reached; res.seldepth=maxPly; res.nodes=nodes; res.rootScores=rootScores;
    res.timeMs = (int)(System.currentTimeMillis() - start);
    return res;
  }

  String moveNotation(Move m) {
    if (m.flag=='k') return "O-O" + suffix(m);
    if (m.flag=='q') return "O-O-O" + suffix(m);
    char t = Character.toUpperCase(m.piece);
    String s;
    if (t == 'P') { s = m.captured!=0 ? (""+sqToAlg(m.from).charAt(0)+"x"+sqToAlg(m.to)) : (sqToAlg(m.from)+"-"+sqToAlg(m.to));
      if (m.promotion!=0) s += "=" + Character.toUpperCase(m.promotion); }
    else { String dis="";
      if (t != 'K') { ArrayList<Move> same = new ArrayList<Move>();
        for (Move x : genLegal(turn)) if (x.to==m.to && x.from!=m.from && Character.toUpperCase(x.piece)==t && colorOf(x.piece)==colorOf(m.piece)) same.add(x);
        if (!same.isEmpty()) { boolean sf=false, sr=false; for (Move x : same) { if ((x.from&7)==(m.from&7)) sf=true; if ((x.from>>3)==(m.from>>3)) sr=true; }
          if (!sf) dis=""+sqToAlg(m.from).charAt(0); else if (!sr) dis=""+sqToAlg(m.from).charAt(1); else dis=sqToAlg(m.from); } }
      s = ""+t+dis+(m.captured!=0?"x":"")+sqToAlg(m.to); }
    return s + suffix(m);
  }
  String suffix(Move m) { Undo u = makeMove(m); boolean chk = inCheck(turn); boolean any = !genLegal(turn).isEmpty(); unmakeMove(u); return chk ? (any?"+":"#") : ""; }
}

/* ============================ ІНТЕРФЕЙС ============================ */
Engine eng = new Engine();
char humanColor = 'w';
boolean flipped = false, autoMode = false, paused = false, gameOver = false, thinking = false;
int selected = -1;
ArrayList<Move> targets = new ArrayList<Move>();   // легальні ходи з обраної клітинки
ArrayList<Undo> hist = new ArrayList<Undo>();
ArrayList<String> notations = new ArrayList<String>();
int lastFrom = -1, lastTo = -1;
int depthSetting = 6;
ArrayList<ScoredMove> thoughts = new ArrayList<ScoredMove>();
SearchResult lastRes = null;
String statusMsg = "Хід білих";
String endgameMsg = "";
long nextMoveAt = 0;

// геометрія
float margin = 12, boardSize, bx, by, cell, panelY;
int[] btnId = new int[8];
float[] btnX = new float[8], btnY = new float[8], btnW = new float[8], btnH = new float[8];
String[] btnLabel = new String[8];
int nBtn = 0;

void setup() {
  size(480, 820);
  frameRate(30);
  newGame();
}

int budgetFor(int d) { return d <= 2 ? 700 : d <= 4 ? 1400 : d <= 6 ? 2800 : d <= 8 ? 5500 : 9000; }

int majorCount() { int m = 0; for (int i = 0; i < 64; i++) { char p = eng.b[i]; if (p != 0 && Character.toUpperCase(p) != 'P' && Character.toUpperCase(p) != 'K') m++; } return m; }

void newGame() {
  eng.parseFen(Engine.START_FEN);
  flipped = (humanColor == 'b');
  selected = -1; targets = new ArrayList<Move>(); hist = new ArrayList<Undo>(); notations = new ArrayList<String>();
  gameOver = false; lastFrom = -1; lastTo = -1; thoughts = new ArrayList<ScoredMove>(); lastRes = null;
  paused = false; thinking = false;
  statusMsg = "Хід білих"; nextMoveAt = millis() + 400;
}

void afterMove() {
  if (checkGameEnd()) return;
  if (autoMode) { if (paused) return; nextMoveAt = millis() + 350; }
  else if (eng.turn != humanColor) nextMoveAt = millis() + 60;
}

boolean checkGameEnd() {
  if (eng.genLegal(eng.turn).isEmpty()) {
    gameOver = true;
    statusMsg = eng.inCheck(eng.turn) ? (eng.turn == 'w' ? "Мат! Перемогли чорні" : "Мат! Перемогли білі") : "Пат — нічия";
    return true;
  }
  if (eng.half >= 100) { gameOver = true; statusMsg = "Нічия: правило 50 ходів"; return true; }
  int minors = 0; boolean enough = false;
  for (int i = 0; i < 64; i++) { char p = eng.b[i]; if (p == 0) continue; char t = Character.toUpperCase(p);
    if (t == 'K') continue; if (t == 'P' || t == 'R' || t == 'Q') { enough = true; break; } minors++; }
  if (!enough && minors <= 1) { gameOver = true; statusMsg = "Нічия: недостатньо матеріалу"; return true; }
  return false;
}

void humanMove(Move m) {
  if (thinking || gameOver || autoMode || eng.turn != humanColor) return;
  notations.add(eng.moveNotation(m));
  hist.add(eng.makeMove(m));
  lastFrom = m.from; lastTo = m.to;
  selected = -1; targets = new ArrayList<Move>();
  afterMove();
}

void engineMove() {
  int effDepth = depthSetting + (majorCount() <= 4 ? 2 : 0);
  SearchResult r = eng.findBestMove(effDepth, budgetFor(depthSetting));
  if (r == null) { checkGameEnd(); return; }
  lastRes = r;
  thoughts = r.rootScores;
  // «думки» у консоль (усі ходи з оцінкою)
  println("==== думки (глибина " + r.depth + ", у дереві " + r.seldepth + ", вузлів " + r.nodes + ", " + r.timeMs + " мс) ====");
  for (ScoredMove sm : r.rootScores) println("  " + eng.moveNotation(sm.move) + "\t" + (sm.score / 100.0));
  notations.add(eng.moveNotation(r.move));
  hist.add(eng.makeMove(r.move));
  lastFrom = r.move.from; lastTo = r.move.to;
  checkGameEnd();
  if (!gameOver) afterMove();
}

void handleClick(int idx) {
  if (thinking || gameOver || autoMode || eng.turn != humanColor) return;
  Move chosen = null;
  for (Move t : targets) if (t.to == idx) { if (chosen == null || t.promotion == 'Q') chosen = t; }
  if (chosen != null) { humanMove(chosen); return; }
  char p = eng.b[idx];
  if (p != 0 && Engine.colorOf(p) == humanColor) {
    selected = idx; targets = new ArrayList<Move>();
    for (Move m : eng.genLegal(eng.turn)) if (m.from == idx) targets.add(m);
  } else { selected = -1; targets = new ArrayList<Move>(); }
}

void mousePressed() {
  if (bx <= mouseX && mouseX < bx + boardSize && by <= mouseY && mouseY < by + boardSize) {
    int dc = (int)((mouseX - bx) / cell), dr = (int)((mouseY - by) / cell);
    int idx = flipped ? (7 - dr) * 8 + (7 - dc) : dr * 8 + dc;
    handleClick(idx); return;
  }
  int hit = hitButton(mouseX, mouseY);
  if (hit == 1) newGame();
  else if (hit == 2) { if (!thinking && hist.size() > 0) undoMove(); }
  else if (hit == 3) flipped = !flipped;
  else if (hit == 4) { depthSetting = depthSetting % 10 + 1; }
  else if (hit == 5) { humanColor = humanColor == 'w' ? 'b' : 'w'; newGame(); }
  else if (hit == 6) { /* підказка */ if (!thinking && !gameOver && !autoMode && eng.turn == humanColor && !eng.genLegal(eng.turn).isEmpty()) { SearchResult r = eng.findBestMove(4, 1200); if (r != null) { selected = r.move.from; targets = new ArrayList<Move>(); targets.add(r.move); } } }
  else if (hit == 7) { if (!autoMode) { autoMode = true; paused = false; } else paused = !paused; if (autoMode && !paused) nextMoveAt = millis() + 60; }
}

void undoMove() {
  int pops = Math.min(2, hist.size());
  for (int i = 0; i < pops; i++) { eng.unmakeMove(hist.remove(hist.size() - 1)); notations.remove(notations.size() - 1); }
  gameOver = false; selected = -1; targets = new ArrayList<Move>();
  lastFrom = hist.size() > 0 ? hist.get(hist.size() - 1).move.from : -1;
  lastTo = hist.size() > 0 ? hist.get(hist.size() - 1).move.to : -1;
  if (autoMode) paused = true;
}

/* ---------------- малювання ---------------- */
void draw() {
  background(22, 23, 34);
  layout();
  drawBoard();
  drawPanel();
  // хід рушія
  if (!gameOver && (autoMode ? !paused : eng.turn != humanColor) && millis() >= nextMoveAt) {
    thinking = true; engineMove(); thinking = false;
  }
}

void layout() {
  boardSize = Math.min(width - 2 * margin, height * 0.56f);
  bx = (width - boardSize) / 2f;
  by = margin;
  cell = boardSize / 8f;
  panelY = by + boardSize + 8;
  nBtn = 0;
  float w3 = (width - 2 * margin - 2 * 8) / 3f;
  addBtn(1, margin,                  panelY, w3, 30, "Нова гра");
  addBtn(2, margin + (w3 + 8),       panelY, w3, 30, "Скасувати");
  addBtn(3, margin + 2 * (w3 + 8),   panelY, w3, 30, "Перевернути");
  float y2 = panelY + 38;
  addBtn(4, margin,                  y2, w3, 30, "Глибина: " + depthSetting);
  addBtn(5, margin + (w3 + 8),       y2, w3, 30, humanColor == 'w' ? "Колір: білі" : "Колір: чорні");
  addBtn(6, margin + 2 * (w3 + 8),   y2, w3, 30, "Підказка");
  float y3 = y2 + 38;
  addBtn(7, margin, y3, width - 2 * margin, 30,
    autoMode ? (paused ? "Продовжити автогру" : "ПАУЗА автогри") : "Комп'ютер проти комп'ютера");
}

void addBtn(int id, float x, float y, float w, float h, String label) {
  btnId[nBtn] = id; btnX[nBtn] = x; btnY[nBtn] = y; btnW[nBtn] = w; btnH[nBtn] = h; btnLabel[nBtn] = label; nBtn++;
}
int hitButton(float mx, float my) {
  for (int i = 0; i < nBtn; i++) if (mx >= btnX[i] && mx <= btnX[i] + btnW[i] && my >= btnY[i] && my <= btnY[i] + btnH[i]) return btnId[i];
  return -1;
}

void drawBoard() {
  for (int dr = 0; dr < 8; dr++) for (int dc = 0; dc < 8; dc++) {
    int idx = flipped ? (7 - dr) * 8 + (7 - dc) : dr * 8 + dc;
    int row = idx >> 3, col = idx & 7;
    float x = bx + dc * cell, y = by + dr * cell;
    boolean light = (((row + col) & 1) == 0);
    fill(light ? color(238,238,210) : color(111,155,86));
    noStroke(); rect(x, y, cell, cell);
    if (idx == selected) { fill(246,246,105,150); rect(x, y, cell, cell); }
    if (idx == lastFrom || idx == lastTo) { fill(255,225,90,90); rect(x, y, cell, cell); }
    if (eng.inCheck(eng.turn) && idx == eng.kingSquare(eng.turn)) { fill(255,60,60,120); ellipse(x + cell/2, y + cell/2, cell, cell); }
    // підказки ходів
    for (Move t : targets) if (t.to == idx) {
      if (eng.b[idx] != 0) { noFill(); stroke(40,110,60,200); strokeWeight(4); ellipse(x + cell/2, y + cell/2, cell * 0.9f, cell * 0.9f); noStroke(); }
      else { fill(40,110,60,160); noStroke(); ellipse(x + cell/2, y + cell/2, cell * 0.28f, cell * 0.28f); }
    }
    // координати
    fill(light ? color(111,155,86) : color(238,238,210)); textSize(9); textAlign(LEFT, TOP);
    if (dr == 7) text("" + (char)('a' + col), x + 3, y + cell - 12);
    if (dc == 0) text("" + (8 - row), x + 3, y + 2);
    // фігура
    char p = eng.b[idx];
    if (p != 0) drawPiece(p, x + cell/2, y + cell/2, cell);
  }
}

void drawPiece(char p, float cx, float cy, float s) {
  boolean white = Character.isUpperCase(p);
  char t = Character.toLowerCase(p);
  if (white) { fill(248,248,248); stroke(30,30,30); } else { fill(38,38,42); stroke(225,225,225); }
  strokeWeight(Math.max(1, s * 0.035f));
  float r = s * 0.5f;
  ellipse(cx, cy + r * 0.60f, r * 0.95f, r * 0.34f);   // база
  if (t == 'p') {
    ellipse(cx, cy - r * 0.10f, r * 0.55f, r * 0.55f);
    rect(cx - r * 0.24f, cy + r * 0.02f, r * 0.48f, r * 0.55f, r * 0.12f);
  } else if (t == 'r') {
    rect(cx - r * 0.52f, cy - r * 0.10f, r * 1.04f, r * 0.80f, r * 0.08f);
    rect(cx - r * 0.58f, cy - r * 0.42f, r * 1.16f, r * 0.34f, r * 0.06f);
  } else if (t == 'b') {
    ellipse(cx, cy - r * 0.12f, r * 0.5f, r * 0.75f);
    triangle(cx - r * 0.32f, cy + r * 0.52f, cx + r * 0.32f, cy + r * 0.52f, cx, cy + r * 0.02f);
    ellipse(cx, cy - r * 0.72f, r * 0.2f, r * 0.2f);
  } else if (t == 'q') {
    for (int i = -1; i <= 1; i++) ellipse(cx + i * r * 0.36f, cy - r * 0.52f, r * 0.3f, r * 0.3f);
    ellipse(cx, cy + r * 0.10f, r * 0.66f, r * 0.66f);
    rect(cx - r * 0.42f, cy + r * 0.18f, r * 0.84f, r * 0.5f, r * 0.12f);
  } else if (t == 'k') {
    rect(cx - r * 0.08f, cy - r * 0.86f, r * 0.16f, r * 0.5f);
    rect(cx - r * 0.28f, cy - r * 0.72f, r * 0.56f, r * 0.16f);
    ellipse(cx, cy + r * 0.06f, r * 0.72f, r * 0.72f);
    rect(cx - r * 0.42f, cy + r * 0.18f, r * 0.84f, r * 0.5f, r * 0.12f);
  } else if (t == 'n') {
    beginShape();
    vertex(cx - r * 0.30f, cy + r * 0.66f);
    vertex(cx - r * 0.42f, cy + r * 0.02f);
    vertex(cx - r * 0.30f, cy - r * 0.30f);
    vertex(cx - r * 0.06f, cy - r * 0.48f);
    vertex(cx + r * 0.06f, cy - r * 0.66f);
    vertex(cx + r * 0.26f, cy - r * 0.52f);
    vertex(cx + r * 0.40f, cy - r * 0.22f);
    vertex(cx + r * 0.22f, cy + r * 0.02f);
    vertex(cx + r * 0.34f, cy + r * 0.66f);
    endShape(CLOSE);
  }
  noStroke();
}

void drawPanel() {
  float y = panelY + 3 * 38 + 40;
  textAlign(LEFT, TOP);
  // статус (динамічний)
  fill(230, 232, 240); textSize(15);
  String st;
  if (gameOver) st = statusMsg;
  else if (autoMode && paused) st = "Пауза (натисни кнопку нижче)";
  else st = "Хід " + (eng.turn == 'w' ? "білих" : "чорних") + (eng.inCheck(eng.turn) ? " - шах!" : "");
  text(st, margin, y); y += 22;
  // інфо про пошук
  fill(154, 163, 189); textSize(12);
  if (lastRes != null) {
    text("гл. " + depthSetting + " (" + (majorCount() <= 4 ? "+2 ендшпіль" : "номінал") + ") | у дереві " + lastRes.seldepth + " | вузлів " + lastRes.nodes + " | " + lastRes.timeMs + " мс", margin, y);
  } else text("натисни «Комп... комп» або зроби хід мишкою", margin, y);
  y += 20;
  // примітка про ендшпіль
  int mj = majorCount();
  if (mj <= 4) endgameMsg = "ЕНДШПІЛЬ: мало фігур (" + mj + "). Реальна глибина 9-10.";
  else if (mj <= 7) endgameMsg = "Наближається ендшпіль (" + mj + " фігур).";
  else endgameMsg = "";
  if (endgameMsg.length() > 0) { fill(255, 210, 122); textSize(12); text(endgameMsg, margin, y); }
  y += 20;
  // думки
  fill(154, 163, 189); textSize(12);
  text("ДУМКИ - оцінка всіх ходів (з боку того, хто ходить):", margin, y); y += 18;
  int maxLines = (int)((height - y - 26) / 16);
  if (maxLines < 0) maxLines = 0;
  int shown = 0;
  for (int i = 0; i < thoughts.size() && shown < maxLines; i++, shown++) {
    ScoredMove sm = thoughts.get(i);
    fill(i == 0 ? color(95, 211, 192) : color(224, 226, 234)); textSize(12);
    String lab = Math.abs(sm.score) > 99000 ? (sm.score > 0 ? "#мат" : "-#мат") : (sm.score >= 0 ? "+" : "") + (sm.score / 100.0f);
    text(pad(eng.moveNotation(sm.move), 9) + lab, margin, y); y += 16;
  }
  // ходи внизу
  fill(120, 128, 150); textSize(11);
  String line = movesLine();
  textAlign(LEFT, BOTTOM); text(line, margin, height - 6); textAlign(LEFT, TOP);
}

String pad(String s, int n) { StringBuilder sb = new StringBuilder(s); while (sb.length() < n) sb.append(' '); return sb.toString(); }

String movesLine() {
  StringBuilder sb = new StringBuilder();
  for (int i = 0; i < notations.size(); i++) { if (i % 2 == 0) sb.append((i / 2 + 1)).append('.'); sb.append(notations.get(i)).append(' '); }
  String s = sb.toString();
  if (s.length() > 160) s = "…" + s.substring(s.length() - 160);
  return s;
}
 
