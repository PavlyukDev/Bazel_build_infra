import User

@main
struct EntryPoint {
    static func main() {
        let user = User(name: "John", age: 20, isActive: true)
        print("Hello \(user.name)!")
    }
}