#include <string>
#include <iostream>
#include "cpp/User.h"

using std::string;

int main() {
    User user;
    user.name = "John CPP";
    user.age = 23;
    user.isActive = true;

    std::cout << "Hellp from CPP" << user.name;
}