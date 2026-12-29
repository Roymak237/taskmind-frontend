pipeline {
    agent any

    options {
        disableConcurrentBuilds()
        timestamps()
        skipDefaultCheckout(true)
        buildDiscarder(logRotator(numToKeepStr: '12'))
    }

    triggers {
        pollSCM('H/5 * * * *')
    }

    environment {
        COMPOSE_PROJECT_NAME = 'taskmind'
        TASKMIND_SITE_URL = 'https://taskmind.duckdns.org'
    }

    stages {
        stage('Checkout source') {
            steps {
                dir('taskmind-frontend') {
                    checkout scm
                }
                dir('taskmind-backend') {
                    git branch: 'main', url: 'https://github.com/Roymak237/taskmind-backend.git'
                }
            }
        }

        stage('Build Android APK') {
            steps {
                script {
                    def apkPath = 'taskmind-frontend/build/app/outputs/flutter-apk/app-release.apk'
                    def appSourceChanged = !fileExists(apkPath) || sh(
                        script: 'git -C taskmind-frontend diff --quiet HEAD^ HEAD -- android lib assets pubspec.yaml pubspec.lock',
                        returnStatus: true
                    ) != 0

                    if (appSourceChanged) {
                        def homeVolume = sh(
                            script: "docker inspect kamergo_jenkins --format '{{range .Mounts}}{{if eq .Destination \"/var/jenkins_home\"}}{{.Name}}{{end}}{{end}}'",
                            returnStdout: true
                        ).trim()
                        if (!homeVolume) {
                            error('Could not locate the persistent Jenkins home volume for the Flutter build.')
                        }
                        def workspacePath = env.WORKSPACE.replaceFirst('^/var/jenkins_home/', '')
                        sh """
                            docker run --rm \\
                              -v '${homeVolume}:/jenkins-home' \\
                              -v /home/mc/taskmind/taskmind-debug.keystore:/root/.android/debug.keystore:ro \\
                              -w '/jenkins-home/${workspacePath}/taskmind-frontend' \\
                              ghcr.io/cirruslabs/flutter:stable \\
                              sh -lc 'flutter pub get && flutter build apk --release --dart-define=TASKMIND_API_URL=https://taskmind.duckdns.org'
                        """
                    } else {
                        echo('Flutter inputs did not change. Reusing the last release APK.')
                    }

                    def siteApkPath = 'taskmind-frontend/site/downloads/taskmind.apk'
                    if (fileExists(siteApkPath)) {
                        sh "docker exec -u 0 kamergo_jenkins chmod a+rw '${env.WORKSPACE}/${siteApkPath}'"
                    }
                    sh "mkdir -p taskmind-frontend/site/downloads && cp '${apkPath}' taskmind-frontend/site/downloads/taskmind.apk"
                }
            }
        }

        stage('Prepare deployment environment') {
            steps {
                sh '''
                    set +x
                    docker inspect taskmind-backend-1 --format '{{range .Config.Env}}{{println .}}{{end}}' \\
                      | grep -E '^TASKMIND_(DATABASE_URL|CORS_ORIGINS|BROWSER_HEADLESS|API_KEY)=' \\
                      > taskmind-backend/.env.vps
                    test -s taskmind-backend/.env.vps
                    chmod 600 taskmind-backend/.env.vps
                '''
            }
        }

        stage('Deploy website and API') {
            steps {
                sh '''
                    docker compose -p taskmind -f taskmind-frontend/compose.yml up -d --build
                    docker compose -p taskmind -f taskmind-frontend/compose.yml ps
                    curl --fail --silent --show-error --retry 12 --retry-delay 5 https://taskmind.duckdns.org/health
                    curl --fail --silent --show-error --output /dev/null https://taskmind.duckdns.org/
                    curl --fail --silent --show-error --output /dev/null https://taskmind.duckdns.org/app/
                    curl --fail --silent --show-error --output /dev/null https://taskmind.duckdns.org/downloads/taskmind.apk
                '''
            }
        }
    }

    post {
        always {
            sh 'rm -f taskmind-backend/.env.vps'
        }
        success {
            archiveArtifacts artifacts: 'taskmind-frontend/build/app/outputs/flutter-apk/app-release.apk', fingerprint: true
        }
    }
}
