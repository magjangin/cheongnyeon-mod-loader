import struct, zlib, os
from parse_vx_traps import MarshalReader, decode_str, BASE

def encode_fixnum(n):
    if n == 0:
        return b'\x00'
    if 0 < n < 123:
        return bytes([n + 5])
    if -123 <= n < 0:
        return bytes([256 + (n - 5)])
    if n > 0:
        b = n.to_bytes((n.bit_length() + 7) // 8, 'little')
        return bytes([len(b)]) + b
    raise ValueError(f"Unsupported negative fixnum: {n}")

def encode_ruby_str(raw_bytes, encoding_sym_idx=None, utf8=True):
    # Marshal 4.8 IVAR string with :E => true (UTF-8) or raw bytes
    out = bytearray()
    if utf8:
        out += b'I"' + encode_fixnum(len(raw_bytes)) + raw_bytes
        out += encode_fixnum(1)  # 1 ivar
        if encoding_sym_idx is None:
            out += b':' + encode_fixnum(1) + b'E'
        else:
            out += b';' + encode_fixnum(encoding_sym_idx)
        out += b'T'
    else:
        out += b'"' + encode_fixnum(len(raw_bytes)) + raw_bytes
    return bytes(out)

def dump_scripts_rvdata(scripts):
    # scripts: list of (int_id, str_name, bytes_compressed)
    out = bytearray(b'\x04\x08[')
    out += encode_fixnum(len(scripts))
    sym_E_defined = False
    for sid, name, comp in scripts:
        out += b'[' + encode_fixnum(3)
        out += b'i' + encode_fixnum(sid)
        name_bytes = name.encode('utf-8') if isinstance(name, str) else name
        out += b'I"' + encode_fixnum(len(name_bytes)) + name_bytes
        out += encode_fixnum(1)
        if not sym_E_defined:
            out += b':' + encode_fixnum(1) + b'E'
            sym_E_defined = True
        else:
            out += b';' + encode_fixnum(0)
        out += b'T'
        out += b'"' + encode_fixnum(len(comp)) + comp
    return bytes(out)

scripts_path = os.path.join(BASE, 'scripts.rvdata')
orig_scripts = MarshalReader(open(scripts_path, 'rb').read()).read()

# Convert to clean tuples and remove any previous ModLoader
clean_scripts = []
for item in orig_scripts:
    sid = item[0]
    name = decode_str(item[1])
    comp = item[2] if isinstance(item[2], (bytes, bytearray)) else bytes(item[2])
    if name == 'ModLoader':
        continue
    clean_scripts.append((sid, name, bytes(comp)))

MODLOADER_RUBY = r'''#==============================================================================
# ■ ModLoader (RGSS2 / RPG Maker VX)
#==============================================================================
module ModLoader
  MODS_DIR = "Mods"
  LOG_PATH = "Mods/modloader.log"
  @loaded = []

  def self.log(msg)
    Dir.mkdir(MODS_DIR) unless File.directory?(MODS_DIR)
    File.open(LOG_PATH, "a") { |f| f.puts("[#{Time.now.strftime('%H:%M:%S')}] #{msg}") }
  rescue
  end

  def self.loaded_mods
    @loaded
  end

  def self.load_all
    return unless File.directory?(MODS_DIR)
    File.open(LOG_PATH, "w") { |f| f.puts("=== ModLoader Start ===") } rescue nil
    files = Dir.glob("#{MODS_DIR}/*.rb").sort + Dir.glob("#{MODS_DIR}/*/init.rb").sort
    files.each do |path|
      begin
        code = File.read(path)
        # Strip UTF-8 BOM if present
        code.sub!(/\A\xEF\xBB\xBF/, "")
        eval(code, TOPLEVEL_BINDING, path, 1)
        @loaded << path
        log("Loaded: #{path}")
      rescue Exception => e
        log("ERROR in #{path}: #{e.class}: #{e.message}\n  #{e.backtrace.first(5).join("\n  ")}")
      end
    end
  end
end

ModLoader.load_all
'''

modloader_comp = zlib.compress(MODLOADER_RUBY.encode('utf-8'))
# Insert right before Main (index of 'Main')
main_idx = next((i for i, x in enumerate(clean_scripts) if x[1] == 'Main'), len(clean_scripts))
clean_scripts.insert(main_idx, (99990001, 'ModLoader', modloader_comp))

new_bytes = dump_scripts_rvdata(clean_scripts)
# Verify round-trip parse
verify = MarshalReader(new_bytes).read()
assert len(verify) == len(clean_scripts)
assert decode_str(verify[main_idx][1]) == 'ModLoader'
with open(scripts_path, 'wb') as f:
    f.write(new_bytes)
print(f"Injected ModLoader into scripts.rvdata ({len(clean_scripts)} scripts, {len(new_bytes)} bytes)")
