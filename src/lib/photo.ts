import { ImageManipulator, SaveFormat } from 'expo-image-manipulator';
import * as ImagePicker from 'expo-image-picker';
import { Alert } from 'react-native';
import { api } from './api';

/** Pick a square photo (gallery, or camera when camera = true), shrink it and upload it. Returns its public URL (or null). */
export async function pickAndUpload(camera = false): Promise<string | null> {
  const perm = camera ? await ImagePicker.requestCameraPermissionsAsync() : await ImagePicker.requestMediaLibraryPermissionsAsync();
  if (!perm.granted) {
    Alert.alert(camera ? 'Camera not allowed' : 'Photos not allowed', camera ? 'Allow camera access for Expo Go in your phone settings.' : 'Allow photo access for Expo Go in your phone settings.');
    return null;
  }
  const opts: ImagePicker.ImagePickerOptions = { mediaTypes: ['images'], quality: 1, allowsEditing: true, aspect: [1, 1] };
  const res = camera ? await ImagePicker.launchCameraAsync(opts) : await ImagePicker.launchImageLibraryAsync(opts);
  if (res.canceled || !res.assets[0]) return null;
  const ctx = ImageManipulator.manipulate(res.assets[0].uri);
  ctx.resize({ width: 600 });
  const img = await ctx.renderAsync();
  const out = await img.saveAsync({ compress: 0.7, format: SaveFormat.JPEG, base64: true });
  const url = await api.uploadPhoto(out.base64 ?? '');
  if (!url) Alert.alert('Upload failed', 'The photo could not be uploaded. Try again.');
  return url;
}
