#ifndef BINOT_SOURCES_STREAM_PEER_SOURCE_HPP
#define BINOT_SOURCES_STREAM_PEER_SOURCE_HPP

#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/stream_peer.hpp>

#include "sources/source.hpp"

namespace binot {
  // reads from any StreamPeer; length/seek are unknown unless the peer provides
  // them, so a BinaryReader over this source must rely on buffered reads
  class StreamPeerSource : public Source {
    GDCLASS(StreamPeerSource, Source)

    private:
      godot::Ref<godot::StreamPeer> peer;

    protected:
      static void _bind_methods();

    public:
      StreamPeerSource() = default;
      explicit StreamPeerSource(const godot::Ref<godot::StreamPeer>& _peer);

      bool is_valid() const override;

      int64_t read(uint8_t* dst, const int64_t max_bytes) override;
      bool seek(const int64_t position) override;
      int64_t tell() const override;
      int64_t get_length() const override;
      void close() override;

      int64_t get_available_bytes() const;

      godot::Ref<godot::StreamPeer> get_peer() const;
      void set_peer(const godot::Ref<godot::StreamPeer>& _peer);

      static godot::Ref<StreamPeerSource> create(
        const godot::Ref<godot::StreamPeer>& _peer
      );
  };
}

#endif // BINOT_SOURCES_STREAM_PEER_SOURCE_HPP
