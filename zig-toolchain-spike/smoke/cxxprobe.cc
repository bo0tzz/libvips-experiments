#include <stdexcept>
#include <string>
#include <vector>
#include <memory>
// exercises libc++ (string, vector, shared_ptr), libc++abi (RTTI, exceptions) and the unwinder
extern "C" int cxx_probe(int n) {
  try {
    auto v = std::make_shared<std::vector<std::string>>();
    for (int i = 0; i < n; i++) v->push_back(std::to_string(i));
    if (v->size() == (size_t)n) throw std::runtime_error("caught " + v->back());
  } catch (const std::exception &e) {
    return std::string(e.what()) == "caught " + std::to_string(n - 1) ? 0 : 2;
  }
  return 1;
}
