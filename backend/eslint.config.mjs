import eslint from '@eslint/js';
import prettierConfig from 'eslint-config-prettier';
import prettier from 'eslint-plugin-prettier';
import globals from 'globals';
import tseslint from 'typescript-eslint';

export default tseslint.config(
  { ignores: ['dist/**', 'node_modules/**', 'coverage/**'] },
  { ...eslint.configs.recommended, files: ['src/**/*.ts', 'prisma/**/*.ts'] },
  ...tseslint.configs.recommended.map((config) => ({
    ...config,
    files: ['src/**/*.ts', 'prisma/**/*.ts'],
  })),
  prettierConfig,
  {
    files: ['src/**/*.ts', 'prisma/**/*.ts'],
    languageOptions: { globals: globals.node },
    plugins: { prettier },
    rules: {
      'prettier/prettier': 'error',
      '@typescript-eslint/no-explicit-any': 'off',
    },
  },
);
