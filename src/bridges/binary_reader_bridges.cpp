// bridges to godot so enums work
#include "binary_reader.hpp"

using namespace binot;

int64_t BinaryReader::get_error_bound() const noexcept {
  return static_cast<int64_t>(this->get_error());
}

godot::Ref<BinaryReader> BinaryReader::create_with_source_bound(
  const int64_t _buffer_size,
  const int64_t _endian,
  const godot::Ref<Source> _source
) {
  if (is_valid_buffer_size(_buffer_size) == false)
    return make_failed(Error::InvalidBufferSize);
  if (is_valid_endian(_endian) == false)
    return make_failed(Error::InvalidEndian);

  return create(
    static_cast<size_t>(_buffer_size),
    static_cast<Endian>(_endian),
    _source
  );
}

godot::Ref<BinaryReader> BinaryReader::create_to_memory_bound(
  const godot::PackedByteArray& data,
  const int64_t _buffer_size,
  const int64_t _endian
) {
  if (is_valid_buffer_size(_buffer_size) == false)
    return make_failed(Error::InvalidBufferSize);
  if (is_valid_endian(_endian) == false)
    return make_failed(Error::InvalidEndian);

  return create_to_memory(
    data, static_cast<size_t>(_buffer_size), static_cast<Endian>(_endian)
  );
}

godot::Ref<BinaryReader> BinaryReader::create_to_file_bound(
  const godot::String& path,
  const int64_t _buffer_size,
  const int64_t _endian
) {
  if (is_valid_buffer_size(_buffer_size) == false)
    return make_failed(Error::InvalidBufferSize);
  if (is_valid_endian(_endian) == false)
    return make_failed(Error::InvalidEndian);

  return create_to_file(
    path, static_cast<size_t>(_buffer_size), static_cast<Endian>(_endian)
  );
}

godot::Ref<BinaryReader> BinaryReader::create_from_access_bound(
  const godot::Ref<godot::FileAccess> file,
  const int64_t _buffer_size,
  const int64_t _endian
) {
  if (is_valid_buffer_size(_buffer_size) == false)
    return make_failed(Error::InvalidBufferSize);
  if (is_valid_endian(_endian) == false)
    return make_failed(Error::InvalidEndian);

  return create(
    file, static_cast<size_t>(_buffer_size), static_cast<Endian>(_endian)
  );
}

godot::String BinaryReader::read_string_utf8_bound(const int64_t length_kind) {
  switch (static_cast<LengthKind>(length_kind)) {
    case LengthKind::LENGTH_U8:
    case LengthKind::LENGTH_U16:
    case LengthKind::LENGTH_U32:
    case LengthKind::LENGTH_U64:
      break;
    default:
      this->set_error(Error::UnknownLengthKind);
      return godot::String();
  }
  return this->read_string_utf8(static_cast<LengthKind>(length_kind));
}
