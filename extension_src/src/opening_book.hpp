#pragma once

#include "shogi_utils.hpp"
#include <cstddef>
#include <cstdint>
#include <span>
#include <vector>

class OpeningBook {
public:
	// Returns false and keeps the loaded book when the data is not a valid book.
	[[nodiscard]] bool load(std::span<const uint8_t> data);
	[[nodiscard]] int position_count() const;
	// Best move first. is_capture is not stored and is always false.
	[[nodiscard]] std::vector<Shogi::Move> find(uint64_t hash, int count) const;

private:
	std::vector<uint64_t> hashes_;
	std::vector<uint8_t> moves_;
	size_t moves_per_position_ = 0;
};
