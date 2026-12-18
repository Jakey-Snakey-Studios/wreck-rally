extends Reference
# The web game's sRand(seed): a 32-bit xorshift seeded through Math.imul(seed|0, 2654435761). seeded(seed, fn) swaps
# Math.random for one of these, so anything the web paints "seeded" is the same every visit; this reproduces those numbers.
const MASK = 0xFFFFFFFF
var s = 1

func _init(seed_ = 1): seed_with(seed_)

static func i32(v):   # JS `v|0` (truncate, then wrap to 32 bits)
	var n = int(v) & MASK
	return n - 0x100000000 if n >= 0x80000000 else n

static func imul_u(a, b):   # (Math.imul(a, b) >>> 0)
	a = a & MASK; b = b & MASK
	return ((a & 0xFFFF) * b + ((((a >> 16) * b) & 0xFFFF) << 16)) & MASK

func seed_with(seed_):
	s = imul_u(i32(seed_), 2654435761)
	if s == 0: s = 1

func random():
	s ^= (s << 13) & MASK
	s ^= s >> 17
	s ^= (s << 5) & MASK
	s &= MASK
	return s / 4294967296.0

func rnd(a = 1.0, b = null): return random() * a if b == null else a + random() * (b - a)
func pick(arr): return arr[int(random() * arr.size())]
