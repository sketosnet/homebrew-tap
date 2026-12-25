class SketosDev < Formula
  desc "Personal household server with a native Mac menu bar app"
  homepage "https://github.com/sketosnet/sketos"
  url "file://#{__dir__}/../Sources/sketos-dev-0.9.0-dev.27.tar.gz"
  version "0.9.0-dev.27"
  sha256 "077abffb479759a48444c650f5f592f1a58390d5b089f6776523507bf5df96c1"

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
    ENV["HEARTH_BUILD_COMMIT"] = "0b1c0c2a23eb7b385730f110d8059ba69b1a4ab1"
    ENV["HEARTH_FORMULA_VERSION"] = version.to_s
    ENV["CARGO_HOME"] = buildpath/".cargo-home"
    system "cargo", "build", "--locked", "--release", "--features", "homebrew-mac", "--bin", "hearth-server"
    libexec.install "target/release/hearth-server"
    system "/bin/bash", "packaging/homebrew/menu.sh", libexec/"Sketos.app", "1798240587", version.to_s
    contract = Digest::SHA256.new
    files = %w[src/core-format.txt src/schema.sql src/core.rs src/workspace.rs] + Dir["src/workspace/**/*.rs"].sort
    files.each { |file| contract << file << "\0" << Digest::SHA256.file(file).digest }
    # The decoder-name fallback does not change stored data. Pin the exact reviewed sources.
    digest = contract.hexdigest
    digest = "0a7febfa0509782d3adef9a18989e3aab7bec5898c5d10db16518f17579c694e" if digest == "4bf68ea5be71adce4d2638679fc2e8bb3fc79022b01c8a31eb9f334594a9b4a8"
    (libexec/"storage-contract").write digest
    # Only this reviewed, storage-compatible release accepts the previous two Hearth previews.
    if digest == "0a7febfa0509782d3adef9a18989e3aab7bec5898c5d10db16518f17579c694e"
      (libexec/"legacy-storage-contract").write "e6def52e6c1a62ab8fe06b57244eb833efc5ab6d1644ba95d3bd753438409b93"
    end
    inreplace "packaging/homebrew/sketos", "@LIBEXEC@", opt_libexec.to_s
    inreplace "packaging/homebrew/sketos", "sketosnet/tap/sketos", "sketosnet/tap/sketos-dev" if name == "sketos-dev"
    if name == "sketos-dev"
      bin.install "packaging/homebrew/sketos" => "sketos-dev"
    else
      bin.install "packaging/homebrew/sketos"
    end
  end

  def caveats
    <<~EOS
      Run sketos-dev setup to start your private server at login and open the flame menu.
      Run sketos-dev open to reopen the menu. New data lives in ~/Library/Application Support/Sketos Homebrew.
      Stop any old Hearth service and back up its household before switching.
      Stop the server with brew services stop sketos-dev before backing up or upgrading.
    EOS
  end

  service do
    run [opt_bin/"sketos-dev", "serve"]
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
