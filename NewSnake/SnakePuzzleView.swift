import SwiftUI

struct SnakePuzzleView: View {
    let userId: UUID
    let userManager: UserManager
    let initialTable: Int?
    
    @State private var table = 2
    @State private var showingTableSelector = true
    @State private var showingAdmin = false
    
    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 20) {
                // Header
                HStack {
                    Text("Snake Puzzle")
                        .font(.custom("ChalkboardSE-Bold", size: 30))
                        .foregroundColor(.primary)
                    Spacer()
                    
                    if let currentUser = userManager.currentUser {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(Color(hex: currentUser.avatarColor))
                                .frame(width: 32, height: 32)
                            Text(currentUser.name)
                                .font(.custom("ChalkboardSE-Bold", size: 16))
                                .foregroundColor(.primary)
                        }
                    }
                    
                    Button(action: {
                        showingAdmin = true
                    }) {
                        Image(systemName: "line.3.horizontal")
                            .font(.title2)
                            .foregroundColor(.primary)
                            .padding(12)
                            .background(Color(.systemBackground).opacity(0.8))
                            .clipShape(Circle())
                            .shadow(radius: 4)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                
                // Table indicator
                HStack {
                    Text("Table \(table) Puzzle - Coming Soon")
                        .font(.custom("ChalkboardSE-Regular", size: 18))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Placeholder content
                VStack(spacing: 20) {
                    Text("🧩")
                        .font(.system(size: 80))
                    
                    Text("Snake Puzzle")
                        .font(.custom("ChalkboardSE-Bold", size: 24))
                        .foregroundColor(.primary)
                    
                    Text("Drag-and-drop multiplication practice")
                        .font(.custom("ChalkboardSE-Regular", size: 16))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                
                Spacer()
            }
        }
        .onAppear {
            if let initialTable = initialTable {
                table = initialTable
                showingTableSelector = false
            }
        }
        .sheet(isPresented: $showingTableSelector) {
            TableSelectorView(selectedTable: $table, onConfirm: {
                showingTableSelector = false
            })
        }
    }
}

// MARK: - Table Selector View
struct TableSelectorView: View {
    @Binding var selectedTable: Int
    let onConfirm: () -> Void
    
    private let tables = Array(2...12)
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text("Select Table")
                    .font(.custom("ChalkboardSE-Bold", size: 28))
                    .padding(.top, 20)
                
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 16) {
                    ForEach(tables, id: \.self) { table in
                        Button(action: {
                            selectedTable = table
                        }) {
                            VStack(spacing: 8) {
                                Text("\(table)×")
                                    .font(.custom("ChalkboardSE-Bold", size: 20))
                                
                                Circle()
                                    .fill(selectedTable == table ? Color.green : Color.gray.opacity(0.3))
                                    .frame(width: 12, height: 12)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(selectedTable == table ? Color.green.opacity(0.2) : Color(.secondarySystemBackground))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(selectedTable == table ? Color.green : Color.gray.opacity(0.3), lineWidth: 2)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                
                Spacer()
                
                Button("Start Puzzle") {
                    onConfirm()
                }
                .font(.custom("ChalkboardSE-Bold", size: 18))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.green)
                .foregroundColor(.white)
                .cornerRadius(12)
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .navigationTitle("Snake Puzzle")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
