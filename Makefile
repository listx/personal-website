org_files := $(shell find . \
	\( -path "./codex" \) -prune -o \
	-name "*.org" -exec grep -l "^:ID: " {} +)

obj_files := $(org_files:%.org=%.lobj)

archive_file := site.larc

all: tangle weave lint
.PHONY: all

$(obj_files) &: $(org_files)
	lilac compile $?
	touch $(obj_files)

$(archive_file): $(obj_files)
	lilac archive $^ --out-file $@

tangle: $(archive_file)
	lilac tangle $< --out-dir .
	touch tangle

weave: $(archive_file)
	lilac weave $< --out-dir ./site --write-css --write-js
	touch weave

lint: $(archive_file)
	lilac lint $<
	touch lint

site.tar.gz: $(archive_file) weave vendor/mathjax vendor/mathjax-newcm-font vendor/source-fonts
	rm -f site.tar site.tar.gz
	git -C codex reset --hard
	cd codex && git submodule update --init --recursive

	#
	find codex -path 'codex/deps' -prune -o \
		-type f -name "*.html" \
		-exec sed -i 's|https://cdn.jsdelivr.net/npm/mathjax@4.0.0-beta.4/tex-mml-chtml.js|/vendor/mathjax/tex-mml-chtml.js|g' {} +
	
	find codex -path 'codex/deps' -prune -o -type f -name "*.html" -exec \
		sed -i 's|output:[[:space:]]*{|loader: { paths: { "mathjax-newcm": "/vendor/mathjax-newcm-font" } },\
		output: {|' {} +

	find codex -path 'codex/deps' -prune -o -type f -name "*.html" -exec \
		sed -i 's|src="https://code.jquery.com/jquery-3.6.4.min.js"|src="/vendor/jquery-3.6.4.min.js"|g' {} +

	find codex -path 'codex/deps' -prune -o \
		-type f -name "*.html" -exec \
		sed -i \
		's|href="https://fonts\.googleapis\.com[^"]*"|href="/vendor/source-fonts/source-fonts.css"|g' {} +

	#
	tar cvf site.tar -C site .

	#
	find -L codex -path 'codex/deps/elisp/lilac/deps' -prune -o \
		-type f \
		-not -path '*/.*' \
		\( -name '*.html' -o -name '*.css' -o -name '*.js' -o -name '*.svg' \) \
		| tar rvhf site.tar --hard-dereference --exclude='codex/deps/elisp/lilac/deps' -T -

	#
	tar rvf site.tar vendor
	gzip site.tar

	#
	git -C codex reset --hard

#
vendor/mathjax vendor/mathjax-newcm-font &:
	./vendor-mathjax.sh

vendor/source-fonts:
	./vendor-source-fonts.sh

#
PAGES_DIR := listx.github.io

publish: site.tar.gz
	@test -d $(PAGES_DIR)/.git || { echo "Error: $(PAGES_DIR) is not a git repo." >&2; exit 1; }
	tar -xzf site.tar.gz -C $(PAGES_DIR)
	# The tarball excludes dotfiles, so add these back.
	touch $(PAGES_DIR)/.nojekyll
	cd $(PAGES_DIR) && \
		git add -A && \
		{ git diff --cached --quiet || git commit -m "update"; } && \
		git push
	touch publish

gitconfig:
	git config diff.orderfile .git-orderfile
.PHONY: gitconfig

update:
	niv update nixpkgs --branch nixos-25.11
.PHONY: update

clean:
	git -C codex reset --hard
	rm -rf \
		$(archive_file) \
		$(obj_files) \
		site.tar site.tar.gz \
		site/*
.PHONY: clean
