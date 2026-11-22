if command -v trash > /dev/null; then
   rm() {
      echo "rm is disabled. Use trash instead." >&2
      return 1
   }
fi
