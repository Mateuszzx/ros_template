cmake_minimum_required(VERSION 3.16)
project(demo_desktop)

find_package(ament_cmake REQUIRED)

install(DIRECTORY launch DESTINATION share/${PROJECT_NAME})

ament_package()
