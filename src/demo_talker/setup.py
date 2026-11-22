from setuptools import find_packages, setup

package_name = "demo_talker"

setup(
    name=package_name,
    version="0.0.0",
    packages=find_packages(exclude=["test"]),
    data_files=[
        ("share/ament_index/resource_index/packages", ["resource/" + package_name]),
        ("share/" + package_name, ["package.xml"]),
    ],
    install_requires=["setuptools"],
    zip_safe=True,
    maintainer="Mateusz Wójcik",
    maintainer_email="mateuszwojcikv@gmail.com",
    description="Example Python node that publishes a counter on /chatter.",
    license="MIT",
    extras_require={"test": ["pytest"]},
    entry_points={
        "console_scripts": [
            "talker = demo_talker.talker:main",
        ],
    },
)
