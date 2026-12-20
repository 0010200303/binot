#ifndef BINOT_SOURCES_FILE_ACCESS_SOURCE_HPP
#define BINOT_SOURCES_FILE_ACCESS_SOURCE_HPP

#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/variant/string.hpp>

#include "sources/source.hpp"

namespace binot {
  // reads through a FileAccess, including encrypted/network-backed ones
  class FileAccessSource : public Source {
    GDCLASS(FileAccessSource, Source)

    private:
      godot::Ref<godot::FileAccess> file;
      mutable int64_t cached_length = -1;
      mutable bool length_cached = false;

    protected:
      static void _bind_methods();

    public:
      FileAccessSource() = default;
      explicit FileAccessSource(const godot::Ref<godot::FileAccess>& _file);

      bool is_valid() const override;

      int64_t read(uint8_t* dst, const int64_t max_bytes) override;
      bool seek(const int64_t position) override;
      int64_t tell() const override;
      int64_t get_length() const override;
      void close() override;

      bool is_open() const;

      godot::Ref<godot::FileAccess> get_file() const;
      void set_file(const godot::Ref<godot::FileAccess>& _file);

      static godot::Ref<FileAccessSource> create(
        const godot::Ref<godot::FileAccess>& _file
      );

      static godot::Ref<FileAccessSource> open(
        const godot::String& path,
        godot::FileAccess::ModeFlags mode = godot::FileAccess::READ
      );
  };
}

#endif // BINOT_SOURCES_FILE_ACCESS_SOURCE_HPP
