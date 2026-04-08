# Hosting a MERN App on Microsoft Azure

This guide assumes:

- `client/` contains the React app
- `server/` contains the Node.js/Express API
- MongoDB is hosted on MongoDB Atlas
- Azure hosting target is Azure App Service (Web App)

Supporting files in this folder:

- `.env.azure.example` for environment variable names
- `server.production.example.js` for a production Express entry point
- `backend.package.example.json` for a backend `package.json` baseline
- `deploy-azure.ps1` for Azure CLI deployment

## 1. Verify the app locally

Before deployment, make sure the application runs locally in production-like mode.

Backend requirements:

- Node.js app starts with `npm start`
- Express listens on `process.env.PORT`
- MongoDB connection string comes from an environment variable

Frontend requirements:

- React app builds successfully with `npm run build`
- API base URL is configurable via environment variables if needed

## 2. Prepare environment variables

Do not hardcode secrets in source files.

Typical backend `.env` values:

```env
NODE_ENV=production
PORT=5000
MONGODB_URI=mongodb+srv://<user>:<password>@<cluster-url>/<db>?retryWrites=true&w=majority
JWT_SECRET=replace-this
CLIENT_URL=https://your-app-name.azurewebsites.net
```

If the React app needs build-time variables:

```env
REACT_APP_API_URL=https://your-app-name.azurewebsites.net
```

## 3. Configure Express for production

If you want one Azure Web App to serve both the API and the React frontend, the Express server should serve the built React files.

Example `server.js` or `app.js` setup:

```js
const express = require('express');
const path = require('path');

const app = express();

app.use(express.json());

app.use('/api/example', require('./routes/example'));

if (process.env.NODE_ENV === 'production') {
  const clientBuildPath = path.join(__dirname, 'public');
  app.use(express.static(clientBuildPath));

  app.get('*', (_req, res) => {
    res.sendFile(path.join(clientBuildPath, 'index.html'));
  });
}

const port = process.env.PORT || 5000;
app.listen(port, () => {
  console.log(`Server running on port ${port}`);
});
```

For this structure, copy the React build output into `server/public` before deployment.

## 4. Build the React frontend

From the React app folder:

```bash
npm install
npm run build
```

Then copy the generated `build/` contents into `server/public/`.

A common approach is:

```bash
rm -rf server/public
mkdir -p server/public
cp -r client/build/* server/public/
```

On Windows PowerShell:

```powershell
Remove-Item -Recurse -Force server\public -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Path server\public | Out-Null
Copy-Item -Recurse client\build\* server\public
```

## 5. MongoDB Atlas setup

In MongoDB Atlas:

1. Create a cluster.
2. Create a database user.
3. Add your Azure outbound IP addresses to Atlas Network Access.
4. Copy the connection string.

For early testing, you can temporarily allow `0.0.0.0/0`, but restrict this later.

## 6. Create the Azure Web App

In Azure Portal:

1. Go to Create a resource.
2. Select Web App.
3. Choose:
   - Runtime stack: Node
   - Operating system: Linux is usually the simpler default for Node hosting
   - Region: close to your users and your Atlas region
   - Pricing tier: start small if this is a student or test deployment

Recommended App Service settings:

- Startup command: usually not needed if `package.json` has a valid `start` script
- Node version: align it with your local tested version

## 7. Required `package.json` checks

Backend `package.json` should include at minimum:

```json
{
  "scripts": {
    "start": "node server.js"
  },
  "engines": {
    "node": ">=18"
  }
}
```

If your entry file is `app.js` or `index.js`, update the `start` script accordingly.

## 8. Deploy to Azure

You have two common options.

### Option A: Deployment Center with GitHub

1. Open your Web App.
2. Go to Deployment Center.
3. Choose GitHub.
4. Authorize Azure.
5. Select your repository and branch.
6. Let Azure build and deploy automatically.

This is the cleanest option for ongoing deployments.

### Option B: Local Git deployment

1. Open your Web App.
2. Go to Deployment Center.
3. Choose Local Git.
4. Copy the Git URL Azure provides.
5. Add it as a remote in your local repo.

Example:

```bash
git remote add azure https://<app-name>@<app-name>.scm.azurewebsites.net/<app-name>.git
git add .
git commit -m "Prepare app for Azure deployment"
git push azure main
```

If your default branch is not `main`, push the branch you actually use.

### Option C: Azure CLI with the included PowerShell script

If you prefer not to click through the portal, use `deploy-azure.ps1` from this folder.

Example:

```powershell
.\deploy-azure.ps1 `
  -SubscriptionId "<subscription-id>" `
  -ResourceGroup "mern-rg" `
  -Location "eastus" `
  -AppName "your-unique-app-name" `
  -PlanName "mern-plan" `
  -Runtime "NODE|18-lts" `
  -Sku "B1" `
  -MongoDbUri "mongodb+srv://..." `
  -JwtSecret "replace-with-a-secret" `
  -RepoPath "C:\path\to\your\repo" `
  -Branch "main"
```

What the script does:

1. Logs into Azure if needed.
2. Creates the resource group.
3. Creates a Linux App Service plan.
4. Creates the Web App.
5. Adds application settings.
6. Enables Local Git deployment.
7. Pushes your repository to Azure.

Requirements for the script:

- Azure CLI installed
- Git installed
- Your MERN application already committed in a Git repository

## 9. Set Azure application settings

In Azure Portal, open your Web App and go to Configuration.

Add settings such as:

- `NODE_ENV=production`
- `MONGODB_URI=...`
- `JWT_SECRET=...`
- `CLIENT_URL=https://your-app-name.azurewebsites.net`

These are exposed to the Node app as environment variables.

After saving settings, Azure will restart the app.

## 10. Enable Atlas connectivity from Azure

If the app deploys but MongoDB connection fails, this is usually a network allowlist issue.

Check:

1. Azure Web App outbound IP addresses.
2. Atlas Network Access allowlist.
3. Correct database username, password, and database name in `MONGODB_URI`.

You can find outbound IPs in the Azure Web App overview or properties page.

## 11. Validate the deployment

Test these separately:

1. The root URL loads the React app.
2. An API route such as `/api/health` responds successfully.
3. Database-backed features work.
4. Browser refresh on a client-side route does not return `404`.

If refresh fails on React routes, the Express catch-all route is usually missing or misconfigured.

## 12. Recommended project structure for a single Web App deployment

```text
project/
  client/
  server/
    public/
    routes/
    models/
    server.js
    package.json
```

For Azure App Service, the simplest arrangement is usually to deploy from the backend root and let Express serve the React build.

## 13. Common issues

### App starts locally but fails on Azure

- The server is listening on a fixed port instead of `process.env.PORT`
- The `start` script points to the wrong file
- Required environment variables are missing in Azure Configuration

### React app loads but API calls fail

- API URL is wrong in the frontend
- CORS is misconfigured
- The frontend was built against the wrong environment

### MongoDB connection fails

- Atlas IP access list does not allow Azure outbound IPs
- Connection string is malformed
- Credentials contain special characters and were not URL-encoded

## 14. Minimum deployment checklist

- React builds successfully
- Express serves the production build
- Backend uses `process.env.PORT`
- Secrets moved to environment variables
- MongoDB Atlas cluster and user created
- Atlas network access configured
- Azure Web App created
- Azure Configuration variables set
- Deployment succeeds
- App and API both tested after deployment

## 15. Recommended next step if you want code help

If you place your MERN project in this workspace, the next useful step is to wire it for Azure directly by:

- checking the backend startup script
- adding the production static-file serving logic
- verifying the environment variable usage
- preparing the exact deployment command path for your project layout

If you do not have the project in this workspace yet, use the files in this folder as a deployment starter pack and adapt them to your repo.