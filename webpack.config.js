var webpack = require('webpack');
var path = require('path');

var BUILD_DIR = path.resolve(__dirname, 'dist');
var APP_DIR = path.resolve(__dirname, 'Components');

module.exports = (env) => {
  const isDev = env && env.development;
  return {
    mode: isDev ? 'development' : 'production',
    entry: {
      'index': APP_DIR + '/index.js'
    },
    output: {
      path: BUILD_DIR,
      filename: isDev ? '[name].bundle.js' : '[name].[contenthash].bundle.js',
      library: 'udcalendarkit',
      libraryTarget: 'var',
      clean: true
    },
    module: {
      rules: [
        {
          test: /\.(js|jsx)$/,
          exclude: [/node_modules/, /dist/],
          loader: 'babel-loader',
          options: {
            configFile: path.resolve(__dirname, '.babelrc')
          }
        },
        {
          test: /\.css$/,
          use: ['style-loader', 'css-loader']
        }
      ]
    },
    externals: {
      'react': 'react',
      'react-dom': 'reactdom'
    },
    resolve: {
      extensions: ['.js', '.jsx', '.json']
    }
  };
};
