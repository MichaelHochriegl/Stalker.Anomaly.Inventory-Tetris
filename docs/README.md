# Inventory Tetris website

The [release workflow](../.github/workflows/release.yml) deploys this static site after attaching the verified mod ZIP to a published GitHub release or pre-release. Pushes and pull requests check the site without publishing. Each deployment replaces the previous guide, including when you publish a beta.

## Set up GitHub Pages before the first release

1. In **Settings → Pages → Build and deployment**, set **Source** to **GitHub Actions**. The project already includes the workflow. See [GitHub’s publishing guide](https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages-site).
2. If the **github-pages** environment restricts deployments, allow the release tags you use, for example a tag rule for `v*`. Enable **Issues** in the repository for the report link.
3. Review the GAMMA target and install steps. State supported save versions in the GitHub release notes.

## Publish from GitHub

Create a release on GitHub, choose a **new tag** on the tested commit and publish. The tag is the only version input. The title is free text. For example, `v0.18.0-beta.1` and `0.18.0-beta.1` both produce `Inventory-Tetris-v0.18.0-beta.1.zip`. Use letters, digits, dots, underscores or hyphens, beginning with a letter or digit.

The workflow sets the version in the packaged script, the ZIP filename in the README install instructions and the Field Guide. The README heading always stays **Inventory Tetris**. The workflow preserves the exact tag in all GitHub links. No source edits or version commits are needed. The **pages** job reports the site URL.

### Recover a release that has no ZIP

If a release was published before tag-driven builds were added, open **Actions → Test and release Inventory Tetris → Run workflow** on the updated default branch. Enter the existing published tag. The retry verifies that `gamedata/`, `README.md` and `LICENSE` still match the tagged commit before attaching the ZIP and deploying the guide. It leaves existing assets intact.

If only the Pages deployment failed, correct the settings and rerun the failed job.

## Preview locally

Open [index.html](index.html) for the development preview. Release links stay hidden in this copy. For a release preview, run the following from the project root using your repository name.

```sh
python3 tools/pages.py OWNER/REPOSITORY --tag v0.18.0-beta.1
```

Open `dist/pages/index.html`. Use a published tag to test live downloads. Without a tag the builder uses a dummy preview tag for local checks. It sets the download, release notes, issues, source and license links in the generated HTML, so the links work without JavaScript. The generated folder stays outside the mod archive.

## Gameplay and First Raid

The eight gameplay clips and the two First Raid comparisons live in `assets/demos/`. Each silent VP9 WebM has a matching WebP poster. The comparison splits one recording at the inventory reopening between the backpack and pocket examples.

- To replace a clip, export a 16∶9 crop with FFmpeg using `-map 0:v:0 -an -map_metadata -1`. Keep the original recordings outside the site. Update its poster, caption and displayed duration in `index.html`.
- To add a clip, pair a button’s `aria-controls` with the new figure’s `id`. Players use native controls and loop in view. Reduced motion leaves playback to the visitor.
- Check the streams with `ffprobe -v error -show_entries stream=codec_type assets/demos/pack.webm`. Only a video stream should appear.

## Maintain the guide

- Set `trailer.src` in `site.js` to a page-relative path such as `assets/trailer.mp4` or a public HTTPS URL. Set `trailer.captions` to an optional same-origin English WebVTT file. An empty source hides the trailer.
- Review the GAMMA target and save guidance in `index.html` when compatibility changes.
- The overview and workbench use `inventory.js` and the mod’s artwork in `assets/kit/`. The full preview and JavaScript fallback use `assets/field-kit.webp`. When replacing it with a capture, update the dimensions, alt text, and caption in `index.html`.
- The Field Guide’s layout picker uses examples from `gamedata/configs/inventory_tetris/`. If those profiles change, update the matching option values in `index.html`. The site derives usable cell counts and compartment counts from the maps.
