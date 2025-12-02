#!/bin/bash
# Nginx web server template

set -e

echo "=== Installing Nginx Web Server ==="

# Update system
sudo apt-get update

# Install Nginx
sudo apt-get install -y nginx certbot python3-certbot-nginx

# Configure firewall
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp

# Create default page
cat <<'HTML' | sudo tee /var/www/html/index.html
<!DOCTYPE html>
<html>
<head>
    <title>Ghost Cloud - Web Server</title>
    <style>
        body {
            font-family: Arial, sans-serif;
            text-align: center;
            padding: 50px;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
        }
        h1 { font-size: 48px; margin-bottom: 30px; }
        .info {
            background: rgba(255,255,255,0.1);
            padding: 30px;
            border-radius: 15px;
            backdrop-filter: blur(10px);
            max-width: 600px;
            margin: 0 auto;
        }
        .info p { font-size: 20px; margin: 10px 0; }
    </style>
</head>
<body>
    <h1>👻 Ghost Cloud</h1>
    <div class="info">
        <p><strong>Web Server Ready!</strong></p>
        <p><strong>Hostname:</strong> $(hostname)</p>
        <p><strong>IP:</strong> $(hostname -I | awk '{print $1}')</p>
        <p><strong>Time:</strong> $(date)</p>
    </div>
</body>
</html>
HTML

# Enable and start Nginx
sudo systemctl enable nginx
sudo systemctl start nginx

echo "=== Nginx Web Server Ready ==="
echo "Visit: http://$(hostname -I | awk '{print $1}')"
