// s2unpack: unpack a S.T.A.L.K.E.R. 2 .sav file.
// Layout seen in the saves: u32 unpacked size | Oodle (Kraken) stream | 4 bytes (checksum?).
// Decompression uses Kraken_Decompress from ooz (https://github.com/powzix/ooz), linked by the .bat.
//
//   s2unpack <in.sav> <out.bin>
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <cstring>
#include <vector>

int Kraken_Decompress(const unsigned char *src, size_t src_len, unsigned char *dst, size_t dst_len);

int main(int argc, char **argv) {
  if (argc < 3) { std::fprintf(stderr, "usage: s2unpack <in.sav> <out.bin>\n"); return 1; }
  FILE *f = std::fopen(argv[1], "rb");
  if (!f) { std::fprintf(stderr, "cannot open %s\n", argv[1]); return 1; }
  std::fseek(f, 0, SEEK_END);
  long n = std::ftell(f);
  std::fseek(f, 0, SEEK_SET);
  std::vector<unsigned char> in(n > 0 ? n : 0);
  if (n < 12 || std::fread(in.data(), 1, n, f) != (size_t)n) { std::fclose(f); std::fprintf(stderr, "%s: too short\n", argv[1]); return 1; }
  std::fclose(f);

  uint32_t raw = 0;
  std::memcpy(&raw, in.data(), 4);
  uint32_t tail = 0;
  std::memcpy(&tail, in.data() + n - 4, 4);
  if (raw == 0 || raw > 0x40000000u) { std::fprintf(stderr, "%s: unexpected unpacked size %u\n", argv[1], raw); return 2; }

  std::vector<unsigned char> out((size_t)raw + 64); // the decoder may write a little past the end
  // ooz requires the input to end exactly where the stream ends: without the 4 trailing bytes, then with them
  int got = Kraken_Decompress(in.data() + 4, (size_t)(n - 8), out.data(), raw);
  if (got != (int)raw) got = Kraken_Decompress(in.data() + 4, (size_t)(n - 4), out.data(), raw);
  std::printf("%s: file %ld bytes, unpacked size %u, result %d, last 4 bytes %08X\n", argv[1], n, raw, got, tail);
  if (got != (int)raw) { std::fprintf(stderr, "%s: decompression failed\n", argv[1]); return 3; }

  FILE *o = std::fopen(argv[2], "wb");
  if (!o) { std::fprintf(stderr, "cannot write %s\n", argv[2]); return 1; }
  std::fwrite(out.data(), 1, raw, o);
  std::fclose(o);
  return 0;
}
