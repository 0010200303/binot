#include "binary_reader.hpp"

#include <algorithm>

#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/core/class_db.hpp>

#include "bridges/enum_bindings.hpp"

using namespace binot;

BinaryReader::BinaryReader(
  const size_t _buffer_size,
  const Endian _endian,
  const godot::Ref<Source>& _source
) : buffer_size(_buffer_size),
    endian(_endian),
    swap_bytes(
      ((_endian == Endian::Little) ||
       (_endian == Endian::Native && binot::host_is_little())) !=
        binot::host_is_little()
    ),
    source(_source) {
  if (this->source.is_null() || this->source->is_valid() == false)
    this->set_error(Error::SourceInvalid);
}

godot::Ref<BinaryReader> BinaryReader::make_failed(
  const Error _error,
  const Endian _endian
) {
  godot::Ref<BinaryReader> reader(memnew(BinaryReader(
    0, _endian, godot::Ref<Source>(MemorySource::create())
  )));
  reader->set_error(_error);
  return reader;
}

godot::Ref<BinaryReader> BinaryReader::create(
  const size_t _buffer_size,
  const Endian _endian,
  const godot::Ref<Source>& _source
) {
  return godot::Ref<BinaryReader>(
    memnew(BinaryReader(_buffer_size, _endian, _source))
  );
}

godot::Ref<BinaryReader> BinaryReader::create_to_memory(
  const godot::PackedByteArray& data,
  const size_t _buffer_size,
  const Endian _endian
) {
  return create(
    _buffer_size, _endian, godot::Ref<Source>(MemorySource::create(data))
  );
}

godot::Ref<BinaryReader> BinaryReader::create_to_file(
  const godot::String& path,
  const size_t _buffer_size,
  const Endian _endian
) {
  godot::Ref<FileAccessSource> file_source = FileAccessSource::open(
    path, godot::FileAccess::READ
  );
  if (file_source.is_null())
    return make_failed(Error::SourceInvalid, _endian);

  return create(
    _buffer_size, _endian, godot::Ref<Source>(file_source)
  );
}

godot::Ref<BinaryReader> BinaryReader::create(
  const godot::Ref<godot::FileAccess>& file,
  const size_t _buffer_size,
  const Endian _endian
) {
  return create(
    _buffer_size, _endian,
    godot::Ref<Source>(FileAccessSource::create(file))
  );
}

godot::Ref<BinaryReader> BinaryReader::create_to_access(
  const godot::Ref<godot::FileAccess>& file,
  const size_t _buffer_size,
  const Endian _endian
) {
  return create(file, _buffer_size, _endian);
}

void BinaryReader::set_source(const godot::Ref<Source> new_source) {
  this->source = new_source;
  this->buffer.clear();
  this->buffer_position = 0;
  this->buffer_length = 0;
  this->position = 0;

  if (this->source.is_null() || this->source->is_valid() == false)
    this->set_error(Error::SourceInvalid);
}

void BinaryReader::close() {
  if (this->source.is_valid())
    this->source->close();
}

bool BinaryReader::refill() {
  if (this->buffer_size == 0 || this->source.is_null())
    return false;

  if (this->buffer.size() < this->buffer_size)
    this->buffer.resize(this->buffer_size);

  this->buffer_position = 0;
  this->buffer_length = 0;

  const int64_t read_count = this->source->read(
    this->buffer.data(),
    static_cast<int64_t>(this->buffer_size)
  );
  if (read_count < 0) {
    this->set_error(Error::SourceReadFailed);
    return false;
  }

  this->buffer_length = static_cast<size_t>(read_count);
  return read_count > 0;
}

bool BinaryReader::read_raw(void* dst, const size_t size) {
  if (this->has_error() == true)
    return false;
  if (this->source.is_null()) {
    this->set_error(Error::SourceInvalid);
    return false;
  }
  if (size == 0)
    return true;

  uint8_t* out = static_cast<uint8_t*>(dst);
  size_t out_read = 0;

  while (out_read < size) {
    const size_t available = this->buffer_length - this->buffer_position;
    if (available > 0) {
      const size_t count = std::min(available, size - out_read);
      
      std::memcpy(out + out_read, this->buffer.data() + this->buffer_position, count);
      this->buffer_position += count;
      this->position += static_cast<int64_t>(count);
      out_read += count;

      continue;
    }

    if (this->buffer_size == 0) {
      const int64_t read_count = this->source->read(
        out + out_read, static_cast<int64_t>(size - out_read)
      );
      if (read_count < 0) {
        this->set_error(Error::SourceReadFailed);
        return false;
      }
      if (read_count == 0) {
        this->set_error(Error::UnexpectedEnd);
        return false;
      }

      out_read += static_cast<size_t>(read_count);
      this->position += read_count;

      continue;
    }

    if (this->refill() == false) {
      this->set_error(Error::UnexpectedEnd);
      return false;
    }
  }
  return true;
}

int64_t BinaryReader::get_remaining() const {
  if (this->source.is_null())
    return -1;

  const int64_t length = this->source->get_length();
  if (length < 0)
    return -1;
  return length - this->position;
}

bool BinaryReader::is_eof() const {
  if (this->has_error() == true)
    return false;
  if (this->buffer_position < this->buffer_length)
    return false;

  return this->get_remaining() == 0;
}

bool BinaryReader::seek(const int64_t new_position) {
  if (this->has_error() == true || this->source.is_null())
    return false;
  if (new_position < 0)
    return false;

  if (this->source->seek(new_position) == false) {
    this->set_error(Error::SourceReadFailed);
    return false;
  }

  this->buffer_position = 0;
  this->buffer_length = 0;
  this->position = new_position;
  return true;
}

bool BinaryReader::skip(const int64_t byte_count) {
  if (byte_count < 0)
    return false;
  if (byte_count == 0)
    return true;

  // easier path for small skip
  if (this->buffer_position == this->buffer_length && this->source.is_valid() &&
      this->source->seek(this->position + byte_count) == true) {
    this->position += byte_count;
    return true;     
  }

  uint8_t scratch[256];
  int64_t remaining = byte_count;
  while (remaining > 0) {
    const size_t chunk = static_cast<size_t>(std::min<int64_t>(remaining, sizeof(scratch)));
    if (this->read_raw(scratch, chunk) == false)
      return false;
    remaining -= static_cast<int64_t>(chunk);
  }

  return true;
}

godot::PackedByteArray BinaryReader::read_bytes(const int64_t byte_count) {
  godot::PackedByteArray out;
  if (byte_count <= 0)
    return out;
  if (out.resize(byte_count) != godot::OK) {
    this->set_error(Error::UnexpectedEnd);
    return out;
  }

  if (this->read_raw(out.ptrw(), static_cast<size_t>(byte_count)) == false)
    out.clear();
  return out;
}

float BinaryReader::read_f32() {
  const uint32_t bits = this->read_scalar<uint32_t>();
  float value;
  std::memcpy(&value, &bits, sizeof(value));
  return value;
}

double BinaryReader::read_f64() {
  const uint64_t bits = this->read_scalar<uint64_t>();
  double value;
  std::memcpy(&value, &bits, sizeof(value));
  return value;
}

int64_t BinaryReader::read_length_prefix(const LengthKind length_kind) {
  if (this->has_error() == true)
    return 0;

  switch (length_kind) {
    case LengthKind::LENGTH_U8:
      return this->read_u8();
    case LengthKind::LENGTH_U16:
      return this->read_u16();
    case LengthKind::LENGTH_U32:
      return this->read_u32();
    case LengthKind::LENGTH_U64:
      return static_cast<int64_t>(this->read_u64());
    default:
      this->set_error(Error::UnknownLengthKind);
      return 0;
  }
}

godot::String BinaryReader::read_string_utf8(const LengthKind length_kind) {
  const int64_t byte_length = this->read_length_prefix(length_kind);
  if (this->has_error() == true || byte_length <= 0)
    return godot::String();

  const int64_t remaining = this->get_remaining();
  if (remaining >= 0 && byte_length > remaining) {
    this->set_error(Error::UnexpectedEnd);
    return godot::String();
  }

  const godot::PackedByteArray bytes = this->read_bytes(byte_length);
  if (this->has_error() == true || bytes.size() != byte_length)
    return godot::String();

  return godot::String::utf8(reinterpret_cast<const char*>(bytes.ptr()), bytes.size());
}

void BinaryReader::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  const godot::StringName _class = get_class_static();

  binot::bind_endian_enum(_class);
  binot::bind_length_kind_enum(_class);

  ClassDB::bind_integer_constant(
    _class, "Error", "NONE", static_cast<int64_t>(Error::None)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "UNEXPECTED_END",
    static_cast<int64_t>(Error::UnexpectedEnd)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "SOURCE_INVALID",
    static_cast<int64_t>(Error::SourceInvalid)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "SOURCE_READ_FAILED",
    static_cast<int64_t>(Error::SourceReadFailed)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "INVALID_BUFFER_SIZE",
    static_cast<int64_t>(Error::InvalidBufferSize)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "INVALID_ENDIAN",
    static_cast<int64_t>(Error::InvalidEndian)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "UNKNOWN_LENGTH_KIND",
    static_cast<int64_t>(Error::UnknownLengthKind)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "UNKNOWN", static_cast<int64_t>(Error::Unknown)
  );

  ClassDB::bind_static_method(
    _class,
    D_METHOD("create_with_source", "buffer_size", "endian", "source"),
    &BinaryReader::create_with_source_bound
  );
  ClassDB::bind_static_method(
    _class,
    D_METHOD("create_to_memory", "data", "buffer_size", "endian"),
    &BinaryReader::create_to_memory_bound,
    static_cast<int64_t>(0),
    static_cast<int64_t>(Endian::Little)
  );
  ClassDB::bind_static_method(
    _class,
    D_METHOD("create_to_file", "path", "buffer_size", "endian"),
    &BinaryReader::create_to_file_bound,
    static_cast<int64_t>(8 * 1024 * 1024),
    static_cast<int64_t>(Endian::Little)
  );
  ClassDB::bind_static_method(
    _class,
    D_METHOD("create", "file_access", "buffer_size", "endian"),
    &BinaryReader::create_from_access_bound,
    static_cast<int64_t>(8 * 1024 * 1024),
    static_cast<int64_t>(Endian::Little)
  );
  ClassDB::bind_static_method(
    _class,
    D_METHOD("create_to_access", "file_access", "buffer_size", "endian"),
    &BinaryReader::create_from_access_bound,
    static_cast<int64_t>(8 * 1024 * 1024),
    static_cast<int64_t>(Endian::Little)
  );

  ClassDB::bind_method(
    D_METHOD("set_source", "source"), &BinaryReader::set_source
  );
  ClassDB::bind_method(D_METHOD("get_source"), &BinaryReader::get_source);
  ClassDB::bind_method(D_METHOD("close"), &BinaryReader::close);

  ClassDB::bind_method(
    D_METHOD("get_buffer_size"), &BinaryReader::get_buffer_size
  );
  ClassDB::bind_method(D_METHOD("has_error"), &BinaryReader::has_error);
  ClassDB::bind_method(D_METHOD("get_error"), &BinaryReader::get_error_bound);
  ClassDB::bind_method(D_METHOD("get_position"), &BinaryReader::get_position);
  ClassDB::bind_method(
    D_METHOD("get_remaining"), &BinaryReader::get_remaining
  );
  ClassDB::bind_method(D_METHOD("is_eof"), &BinaryReader::is_eof);

  ClassDB::bind_method(
    D_METHOD("seek", "position"), &BinaryReader::seek
  );
  ClassDB::bind_method(
    D_METHOD("skip", "byte_count"), &BinaryReader::skip
  );
  ClassDB::bind_method(
    D_METHOD("read_bytes", "byte_count"), &BinaryReader::read_bytes
  );

  ClassDB::bind_method(D_METHOD("read_i8"), &BinaryReader::read_i8);
  ClassDB::bind_method(D_METHOD("read_u8"), &BinaryReader::read_u8);
  ClassDB::bind_method(D_METHOD("read_i16"), &BinaryReader::read_i16);
  ClassDB::bind_method(D_METHOD("read_u16"), &BinaryReader::read_u16);
  ClassDB::bind_method(D_METHOD("read_i32"), &BinaryReader::read_i32);
  ClassDB::bind_method(D_METHOD("read_u32"), &BinaryReader::read_u32);
  ClassDB::bind_method(D_METHOD("read_i64"), &BinaryReader::read_i64);
  ClassDB::bind_method(D_METHOD("read_u64"), &BinaryReader::read_u64);
  ClassDB::bind_method(D_METHOD("read_bool"), &BinaryReader::read_bool);

  ClassDB::bind_method(D_METHOD("read_f32"), &BinaryReader::read_f32);
  ClassDB::bind_method(D_METHOD("read_f64"), &BinaryReader::read_f64);

  ClassDB::bind_method(
    D_METHOD("read_string_utf8", "length_kind"),
    &BinaryReader::read_string_utf8_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND)
  );
}
