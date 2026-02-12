const express = require('express');
const app = express();
const port = process.env.PORT || 8080;

// Track server start time for uptime calculation
const startTime = Date.now();

// Health check endpoint
app.get('/health', (req, res) => {
  const uptime = Math.floor((Date.now() - startTime) / 1000);
  res.json({
    status: 'healthy',
    timestamp: new Date().toISOString(),
    uptime: `${uptime} seconds`,
    version: '1.0.0'
  });
});

// Root endpoint
app.get('/', (req, res) => {
  res.json({
    message: 'SRE Test API',
    endpoints: {
      health: '/health',
      status: '/status'
    }
  });
});

// Status endpoint with more details
app.get('/status', (req, res) => {
  res.json({
    status: 'running',
    environment: process.env.NODE_ENV || 'development',
    memory: process.memoryUsage(),
    uptime: process.uptime()
  });
});

// Simulate error endpoint (for testing)
app.get('/error', (req, res) => {
  res.status(500).json({
    error: 'Simulated server error',
    timestamp: new Date().toISOString()
  });
});

app.listen(port, () => {
  console.log(`SRE Test API running on port ${port}`);
  console.log(`Health check: http://localhost:${port}/health`);
});
