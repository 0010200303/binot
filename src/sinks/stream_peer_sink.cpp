#include "sinks/stream_peer_sink.hpp"

#include <cstring>

#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

using namespace binot;

StreamPeerSink::StreamPeerSink(const godot::Ref<godot::StreamPeer>& _peer)
  : peer(_peer) { /* emtpy */ }

bool StreamPeerSink::write(const uint8_t* _data, const size_t _size) {
  if (this->peer.is_null())
    return false;

  if (_size == 0)
    return true;

  // TODO: put_data() only takes PackedByteArray: so copy is unavoidable
  godot::PackedByteArray chunk;
  chunk.resize(static_cast<int64_t>(_size));
  std::memcpy(chunk.ptrw(), _data, _size);

  return this->peer->put_data(chunk) == godot::OK;
}

bool StreamPeerSink::flush() {
  // godot::StreamPeer has no flush (put_data() pushes bytes out)
  return this->peer.is_valid();
}

void StreamPeerSink::close() {
  // connection is managed by caller so don't disconnect
}

bool StreamPeerSink::is_valid() const {
  return this->peer.is_valid();
}

godot::Ref<godot::StreamPeer> StreamPeerSink::get_peer() const {
  return this->peer;
}

void StreamPeerSink::set_peer(const godot::Ref<godot::StreamPeer>& _peer) {
  this->peer = _peer;
}

godot::Ref<StreamPeerSink> StreamPeerSink::create(
  const godot::Ref<godot::StreamPeer>& _peer
) {
  return godot::Ref<StreamPeerSink>(memnew(StreamPeerSink(_peer)));
}

void StreamPeerSink::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  ClassDB::bind_method(D_METHOD("is_valid"), &StreamPeerSink::is_valid);
  ClassDB::bind_method(D_METHOD("get_peer"), &StreamPeerSink::get_peer);
  ClassDB::bind_method(D_METHOD("set_peer", "peer"), &StreamPeerSink::set_peer);

  ClassDB::bind_static_method(
    get_class_static(),
    D_METHOD("create", "peer"),
    &StreamPeerSink::create
  );
}
