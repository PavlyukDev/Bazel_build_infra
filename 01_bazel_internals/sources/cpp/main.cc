#include <string>
#include <iostream>
#include "cpp/User.h"

#ifndef GREETING
#define GREETING "Hello"
#endif

using std::string;

int main() {
    User user;
    user.name = "John CPP";
    user.age = 23;
    user.isActive = true;

    std::cout << GREETING << " from CPP" << user.name;
}