#include "opening_book.hpp"
#include "move_generator.hpp"
#include <algorithm>
#include <cstring>
#include <iterator>
#include <utility>

using Shogi::Move;

namespace {

constexpr size_t HEADER_SIZE = 12;
constexpr size_t KEY_SIZE = sizeof(uint32_t) + sizeof(uint16_t);
constexpr size_t STORED_MOVE_SIZE = sizeof(uint16_t) + sizeof(int16_t);
constexpr int DROP_ORIGIN = Shogi::BOARD_SIZE;
constexpr int PROMOTION_FLAG = 1 << 14;
constexpr uint16_t EMPTY_MOVE = 0xFFFF;

uint16_t encode_move(const Move &move) {
	const int from = move.is_drop ? DROP_ORIGIN + std::to_underlying(move.piece_type)
								  : Shogi::to_index(move.from_col, move.from_row);
	return static_cast<uint16_t>(
			Shogi::to_index(move.to_col, move.to_row) | from << 7 | (move.is_promotion ? PROMOTION_FLAG : 0));
}

template <typename T>
std::vector<T> read_column(const uint8_t *&cursor, size_t count) {
	std::vector<T> column(count);
	if (count > 0) {
		std::memcpy(column.data(), cursor, count * sizeof(T));
	}
	cursor += count * sizeof(T);
	return column;
}

} // namespace

bool OpeningBook::load(std::span<const uint8_t> data) {
	if (data.size() < HEADER_SIZE || std::memcmp(data.data(), "KMBK", 4) != 0) {
		return false;
	}

	uint32_t position_count;
	uint32_t moves_per_position;
	std::memcpy(&position_count, data.data() + 4, sizeof(position_count));
	std::memcpy(&moves_per_position, data.data() + 8, sizeof(moves_per_position));

	// position_count * position_size could overflow.
	const uint64_t body_size = data.size() - HEADER_SIZE;
	const uint64_t position_size = KEY_SIZE + uint64_t{ moves_per_position } * STORED_MOVE_SIZE;
	if (moves_per_position == 0 || body_size % position_size != 0 || body_size / position_size != position_count) {
		return false;
	}

	const size_t move_count = size_t{ position_count } * moves_per_position;
	const uint8_t *cursor = data.data() + HEADER_SIZE;
	std::vector<uint32_t> key_highs = read_column<uint32_t>(cursor, position_count);
	std::vector<uint16_t> key_lows = read_column<uint16_t>(cursor, position_count);
	for (size_t i = 1; i < position_count; ++i) {
		if (std::pair(key_highs[i - 1], key_lows[i - 1]) >= std::pair(key_highs[i], key_lows[i])) {
			return false;
		}
	}

	key_highs_ = std::move(key_highs);
	key_lows_ = std::move(key_lows);
	moves_ = read_column<uint16_t>(cursor, move_count);
	scores_ = read_column<int16_t>(cursor, move_count);
	moves_per_position_ = moves_per_position;
	return true;
}

int OpeningBook::position_count() const {
	return static_cast<int>(key_highs_.size());
}

std::vector<BookMove> OpeningBook::find(BoardState board, int count) const {
	const uint64_t hash = board.get_zobrist_hash();
	const auto highs = std::ranges::equal_range(key_highs_, static_cast<uint32_t>(hash >> 32));
	const auto lows_begin = key_lows_.begin() + (highs.begin() - key_highs_.begin());
	const auto lows_end = lows_begin + std::ranges::ssize(highs);
	const auto low = static_cast<uint16_t>(hash >> 16);
	const auto it = std::lower_bound(lows_begin, lows_end, low);
	if (count <= 0 || it == lows_end || *it != low) {
		return {};
	}

	Shogi::MoveList legal_moves;
	MoveGenerator::get_legal_moves(board, legal_moves);

	std::vector<BookMove> result;
	const size_t begin = static_cast<size_t>(it - key_lows_.begin()) * moves_per_position_;
	for (size_t i = begin; i < begin + moves_per_position_ && moves_[i] != EMPTY_MOVE; ++i) {
		const Move *move = std::ranges::find(legal_moves, moves_[i], encode_move);
		if (move == legal_moves.end()) {
			return {};
		}
		result.push_back({ .move = *move, .score = scores_[i] });
	}
	result.resize(std::min(result.size(), static_cast<size_t>(count)));
	return result;
}
