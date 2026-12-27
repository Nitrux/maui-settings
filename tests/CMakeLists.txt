find_package(Qt6 ${REQUIRED_QT_VERSION} REQUIRED COMPONENTS Test)
add_executable(startupdiscoverytest
    startupdiscoverytest.cpp
    ../src/controllers/audiocontroller.cpp
    ../src/controllers/aboutinfo.cpp
    ../src/controllers/displayscontroller.cpp
    ../src/controllers/flatpakpermissionscontroller.cpp
    ../src/controllers/graphicsmodecontroller.cpp)
set_target_properties(startupdiscoverytest PROPERTIES AUTOMOC ON)
target_include_directories(startupdiscoverytest PRIVATE ../src/controllers)
target_compile_definitions(startupdiscoverytest PRIVATE MAUIKIT_PACKAGE_DIR="${MAUIKIT_PACKAGE_DIR}")
target_link_libraries(startupdiscoverytest PRIVATE
    Qt6::Test Qt6::Concurrent Qt6::Gui KF6::AuthCore KF6::ConfigCore)
add_test(NAME startupdiscoverytest COMMAND startupdiscoverytest)

find_package(Python3 QUIET COMPONENTS Interpreter)
find_program(MSGFMT_EXECUTABLE msgfmt)
if(Python3_Interpreter_FOUND AND MSGFMT_EXECUTABLE)
    add_test(NAME sidebarsearchtest COMMAND Python3::Interpreter "${CMAKE_CURRENT_SOURCE_DIR}/sidebarsearchtest.py")
endif()

add_executable(waydroidtest waydroidtest.cpp ../src/helpers/waydroid.cpp)
set_target_properties(waydroidtest PROPERTIES AUTOMOC ON)
target_link_libraries(waydroidtest PRIVATE waydroid-images Qt6::DBus Qt6::Network Qt6::Test)
add_test(NAME waydroidtest COMMAND waydroidtest)
