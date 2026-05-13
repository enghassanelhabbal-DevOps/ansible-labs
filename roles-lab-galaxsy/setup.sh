#!/bin/bash
# Ansible Lab - Ubuntu Server1 Setup
# Copy and paste each section one by one!

echo "╔════════════════════════════════════════════════════════╗"
echo "║  Ansible Lab - Nginx Role & Galaxy Setup (Ubuntu)    ║"
echo "╚════════════════════════════════════════════════════════╝"
echo ""

# ============================================================
# SECTION 1: الإعدادات الأساسية (Setup SSH)
# ============================================================
echo "🔑 SECTION 1: SSH Setup"
echo "────────────────────────────────────────────────────────"
echo ""
echo "1. Create SSH key (if not exist):"
echo "   ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N ''"
echo ""
echo "2. Copy SSH key to server1:"
echo "   ssh-copy-id -i ~/.ssh/id_rsa.pub ubuntu@server1"
echo ""
echo "3. Test connection:"
echo "   ssh ubuntu@server1 'echo Connected!'"
echo ""
echo "⏸️  اضغط Enter لما تنتهي من الخطوات أعلاه..."
read -p "Continue? (press Enter)"

# ============================================================
# SECTION 2: إنشاء المجلدات والملفات
# ============================================================
echo ""
echo "📂 SECTION 2: Create Project Structure"
echo "────────────────────────────────────────────────────────"
echo ""

# Create directory
mkdir -p ~/ansible-lab
cd ~/ansible-lab
echo "✓ Created ~/ansible-lab"

# Create directories
mkdir -p inventory roles
echo "✓ Created inventory and roles directories"

# ============================================================
# SECTION 3: نسخ ملفات الإعدادات
# ============================================================
echo ""
echo "📋 SECTION 3: Create Configuration Files"
echo "────────────────────────────────────────────────────────"
echo ""

# ansible.cfg
cat > ansible.cfg << 'EOF'
[defaults]
inventory = inventory/hosts.yml
host_key_checking = False
remote_user = ubuntu
private_key_file = ~/.ssh/id_rsa
ansible_python_interpreter=/usr/bin/python3
EOF
echo "✓ Created ansible.cfg"

# hosts.yml - يجب تعديل password
cat > inventory/hosts.yml << 'EOF'
[webservers]
server1 ansible_host=server1 ansible_user=ubuntu

[dbservers]
server1 ansible_host=server1 ansible_user=ubuntu

[all:vars]
ansible_python_interpreter=/usr/bin/python3
EOF
echo "✓ Created inventory/hosts.yml"
echo "⚠️  لو server1 تحتاج sudo password، استخدم: -K flag"

# requirements.yml
cat > requirements.yml << 'EOF'
---
roles:
  - name: geerlingguy.mysql
    src: https://github.com/geerlingguy/ansible-role-mysql.git
    version: '4.6.3'
EOF
echo "✓ Created requirements.yml"

# ============================================================
# SECTION 4: إنشاء Nginx Role
# ============================================================
echo ""
echo "🎯 SECTION 4: Create Nginx Role"
echo "────────────────────────────────────────────────────────"
echo ""

ansible-galaxy role init roles/nginx
echo "✓ Nginx role created"

# حذف الملفات غير المستخدمة
rm -rf roles/nginx/files roles/nginx/vars roles/nginx/tests
echo "✓ Removed unnecessary files"

# ============================================================
# SECTION 5: إضافة ملفات Role
# ============================================================
echo ""
echo "📝 SECTION 5: Create Role Files"
echo "────────────────────────────────────────────────────────"
echo ""

# defaults/main.yml
cat > roles/nginx/defaults/main.yml << 'EOF'
---
nginx_port: 80
nginx_root: /var/www/html
nginx_worker_processes: 2
nginx_max_connections: 1024
site_title: 'My Nginx Site'
nginx_user: www-data
nginx_group: www-data
EOF
echo "✓ Created roles/nginx/defaults/main.yml"

# handlers/main.yml
cat > roles/nginx/handlers/main.yml << 'EOF'
---
- name: Restart nginx
  service:
    name: nginx
    state: restarted
    daemon_reload: yes
  listen: "Restart nginx"
EOF
echo "✓ Created roles/nginx/handlers/main.yml"

# tasks/main.yml
cat > roles/nginx/tasks/main.yml << 'EOF'
---
- name: Update apt cache
  apt:
    update_cache: yes
    cache_valid_time: 3600
  when: ansible_os_family == "Debian"

- name: Install nginx
  apt:
    name: nginx
    state: present
  when: ansible_os_family == "Debian"

- name: Create web root directory
  file:
    path: "{{ nginx_root }}"
    state: directory
    owner: "{{ nginx_user }}"
    group: "{{ nginx_group }}"
    mode: '0755'

- name: Deploy nginx.conf template
  template:
    src: nginx.conf.j2
    dest: /etc/nginx/nginx.conf
    backup: yes
    owner: root
    group: root
    mode: '0644'
  notify: Restart nginx

- name: Validate nginx configuration
  shell: nginx -t
  register: nginx_test
  changed_when: false
  failed_when: nginx_test.rc != 0

- name: Create index.html
  copy:
    content: |
      <!DOCTYPE html>
      <html>
      <head>
        <title>{{ site_title }}</title>
      </head>
      <body>
        <h1>✓ Welcome to {{ inventory_hostname }}</h1>
        <p>Nginx is running successfully!</p>
      </body>
      </html>
    dest: "{{ nginx_root }}/index.html"
    owner: "{{ nginx_user }}"
    group: "{{ nginx_group }}"
    mode: '0644'

- name: Start and enable nginx
  service:
    name: nginx
    state: started
    enabled: yes
EOF
echo "✓ Created roles/nginx/tasks/main.yml"

# templates/nginx.conf.j2
cat > roles/nginx/templates/nginx.conf.j2 << 'EOF'
user {{ nginx_user }};
worker_processes {{ nginx_worker_processes }};
pid /run/nginx.pid;

events {
    worker_connections {{ nginx_max_connections }};
    use epoll;
}

http {
    sendfile on;
    tcp_nopush on;
    tcp_nodelay on;
    keepalive_timeout 65;
    types_hash_max_size 2048;

    include /etc/nginx/mime.types;
    default_type application/octet-stream;

    access_log /var/log/nginx/access.log;
    error_log /var/log/nginx/error.log;

    gzip on;

    server {
        listen {{ nginx_port }};
        listen [::]:{{ nginx_port }};
        
        server_name {{ inventory_hostname }};
        
        root {{ nginx_root }};
        index index.html;

        location / {
            try_files $uri $uri/ =404;
        }

        location ~* \.(jpg|jpeg|png|gif|ico|css|js)$ {
            expires 30d;
        }
    }
}
EOF
echo "✓ Created roles/nginx/templates/nginx.conf.j2"

# meta/main.yml
cat > roles/nginx/meta/main.yml << 'EOF'
---
galaxy_info:
  author: "DevOps Engineer"
  description: "Nginx web server role for Ubuntu"
  min_ansible_version: '2.10'
  
  platforms:
    - name: Ubuntu
      versions:
        - '20.04'
        - '22.04'

  galaxy_tags:
    - nginx
    - webserver
    - ubuntu

dependencies: []
EOF
echo "✓ Created roles/nginx/meta/main.yml"

# ============================================================
# SECTION 6: إنشاء Playbook
# ============================================================
echo ""
echo "🎬 SECTION 6: Create Playbook"
echo "────────────────────────────────────────────────────────"
echo ""

cat > site.yml << 'EOF'
---
- name: Configure web servers with nginx
  hosts: webservers
  become: true
  gather_facts: yes
  
  roles:
    - role: nginx
      vars:
        nginx_port: 80

  post_tasks:
    - name: Check nginx is running
      service:
        name: nginx
        state: started

- name: Configure database servers
  hosts: dbservers
  become: true
  gather_facts: yes
  
  vars:
    mysql_root_password: 'RootPassword123!'
    mysql_databases:
      - name: appdb
    mysql_users:
      - name: appuser
        host: '%'
        password: 'AppPassword123!'
        priv: 'appdb.*:ALL'
  
  roles:
    - role: geerlingguy.mysql
EOF
echo "✓ Created site.yml"

# ============================================================
# SECTION 7: التحضير والتشغيل
# ============================================================
echo ""
echo "🚀 SECTION 7: Prepare and Test"
echo "────────────────────────────────────────────────────────"
echo ""

# Check structure
echo "📂 Project Structure:"
tree -L 2 . 2>/dev/null || find . -type f | head -20
echo ""

# Install Galaxy roles
echo "Installing Galaxy roles..."
ansible-galaxy install -r requirements.yml
echo "✓ Galaxy roles installed"

# List roles
echo ""
echo "Available roles:"
ansible-galaxy list
echo ""

# ============================================================
# SECTION 8: اختبر الاتصال
# ============================================================
echo ""
echo "🔗 SECTION 8: Test Connection"
echo "────────────────────────────────────────────────────────"
echo ""
echo "Testing Ansible connection to server1..."
ansible all -i inventory/hosts.yml -m ping
echo ""

# ============================================================
# SECTION 9: شغّل الـ Playbook
# ============================================================
echo ""
echo "▶️  SECTION 9: Run Playbook"
echo "────────────────────────────────────────────────────────"
echo ""
echo "Ready to run the playbook!"
echo ""
echo "Options:"
echo "1. Standard run:"
echo "   ansible-playbook site.yml"
echo ""
echo "2. Verbose mode:"
echo "   ansible-playbook site.yml -v"
echo ""
echo "3. With sudo password prompt:"
echo "   ansible-playbook site.yml -K"
echo ""
echo "4. Dry-run (check only):"
echo "   ansible-playbook site.yml --check"
echo ""
read -p "Enter your choice (or press Enter to run standard): " choice

case $choice in
  1) ansible-playbook site.yml ;;
  2) ansible-playbook site.yml -v ;;
  3) ansible-playbook site.yml -K ;;
  4) ansible-playbook site.yml --check ;;
  *) ansible-playbook site.yml ;;
esac

echo ""
echo "✓ Playbook completed!"

# ============================================================
# SECTION 10: التحقق من النتائج
# ============================================================
echo ""
echo "✅ SECTION 10: Verification"
echo "────────────────────────────────────────────────────────"
echo ""
echo "Testing nginx on server1..."
ansible webservers -i inventory/hosts.yml -m uri -a "url=http://server1 status_code=200"
echo ""
echo "Getting nginx status:"
ansible webservers -i inventory/hosts.yml -m service -a "name=nginx"
echo ""

echo ""
echo "╔════════════════════════════════════════════════════════╗"
echo "║            ✓ Lab Setup Complete!                      ║"
echo "╚════════════════════════════════════════════════════════╝"
echo ""
echo "Next steps:"
echo "1. Visit http://server1 in your browser"
echo "2. Check logs: ssh ubuntu@server1 'sudo tail -f /var/log/nginx/access.log'"
echo "3. Modify roles/nginx/defaults/main.yml to change settings"
echo "4. Re-run playbook to apply changes: ansible-playbook site.yml"
echo ""