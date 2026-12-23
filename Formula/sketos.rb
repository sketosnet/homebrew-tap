class Sketos < Formula
  desc "Personal household server with a native Mac menu bar app"
  homepage "https://github.com/sketosnet/sketos"
  url "file://#{__dir__}/../Sources/sketos-0.9.0-preview.3.tar.gz"
  version "0.9.0-preview.3"
  sha256 "beb59c8a9415c8ac684957115dc4412f04515ffced78b753a67a30c75edebb35"

  license "MIT"

  depends_on "rust" => :build
  depends_on "exiftool"
  depends_on "ffmpeg"
  depends_on "libheif"
  depends_on :macos
  on_macos do
    depends_on macos: :ventura
  end

  def install
    ENV["HEARTH_BUILD_COMMIT"] = "9d43e2e45702ec91b6ca9f41586eab2d40321b40"
    ENV["HEARTH_FORMULA_VERSION"] = version.to_s
    ENV["CARGO_HOME"] = buildpath/".cargo-home"
    system "cargo", "build", "--locked", "--release", "--features", "homebrew-mac", "--bin", "hearth-server"
    libexec.install "target/release/hearth-server"
    system "/bin/bash", "packaging/homebrew/menu.sh", libexec/"Sketos.app", "3", version.to_s
    contract = Digest::SHA256.new
    files = %w[src/core-format.txt src/schema.sql src/core.rs src/workspace.rs] + Dir["src/workspace/**/*.rs"].sort
    files.each { |file| contract << file << "\0" << Digest::SHA256.file(file).digest }
    (libexec/"storage-contract").write contract.hexdigest
    # Only this reviewed, storage-compatible release accepts the previous two Hearth previews.
    if contract.hexdigest == "0a7febfa0509782d3adef9a18989e3aab7bec5898c5d10db16518f17579c694e"
      (libexec/"legacy-storage-contract").write "e6def52e6c1a62ab8fe06b57244eb833efc5ab6d1644ba95d3bd753438409b93"
    end
    inreplace "packaging/homebrew/sketos", "@LIBEXEC@", opt_libexec.to_s
    bin.install "packaging/homebrew/sketos"
  end

  def caveats
    <<~EOS
      Run sketos setup to start your private server at login and open the flame menu.
      Run sketos open to reopen the menu. New data lives in ~/Library/Application Support/Sketos Homebrew.
      Stop any old Hearth service and back up its household before switching.
      Stop the server with brew services stop sketos before backing up or upgrading.
    EOS
  end

  service do
    run [opt_bin/"sketos", "serve"]
    keep_alive successful_exit: false
    working_dir Dir.home
  end

  test do
    assert_match "Sketos", shell_output("#{libexec}/hearth-server --help")
    system "/usr/bin/codesign", "--verify", "--deep", "--strict", libexec/"Sketos.app"
    system libexec/"hearth-server", "--data", testpath/"core", "--init-only"
    assert_path_exists testpath/"core/state.json"
  end
end
